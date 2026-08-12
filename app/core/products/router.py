import json
from fastapi import APIRouter, HTTPException, Depends
from app.core.database import products_collection, transactions_collection, orders_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from datetime import datetime, timezone
from pydantic import BaseModel
from typing import List, Optional
from bson import ObjectId

router = APIRouter(prefix="/api/products")

class ProductSchema(BaseModel):
    id: Optional[str] = None
    name: str
    sku: str
    category: str
    price: float
    stock: int
    provider: str
    description: Optional[str] = ""
    imageUrl: Optional[str] = None

class RestockRequest(BaseModel):
    productId: str
    addedQuantity: int

async def invalidate_products_cache(seller_id: str):

    # Xóa cache sản phẩm của shop khi có thay đổi dữ liệu kho.
    try:
        pattern = f"products:{seller_id}:*"
        keys = await redis_client.keys(pattern)
        if keys:
            await redis_client.delete(*keys)
            print(f"Redis: Đã xóa {len(keys)} key cache sản phẩm của Shop {seller_id}")
        # Đồng thời xóa cache danh sách giao dịch
        await redis_client.delete(f"transactions:{seller_id}")
        await redis_client.delete(f"shop_charts_all:{seller_id}")
        for filt in ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"]:
            await redis_client.delete(f"inventory_chart:{seller_id}:{filt}")
        print(f"Redis: Đã xóa cache giao dịch kho và biểu đồ kho của Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi khi xóa cache sản phẩm: {e}")

# Endpoint lấy danh sách sản phẩm
@router.get("", response_model=List[ProductSchema])
async def get_products(
    category: Optional[str] = None,
    provider: Optional[str] = None,
    seller_id: str = Depends(get_seller_id)
):
    cat_str = category if category else "all"
    prov_str = provider if provider else "all"
    cache_key = f"products:{seller_id}:{cat_str}:{prov_str}"
    
    try:
        cached_data = await redis_client.get(cache_key)
        if cached_data:
            print(f"Redis: Lấy danh sách sản phẩm từ cache cho Shop {seller_id}")
            return json.loads(cached_data)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache: {e}")
        
    query = {"sellerId": seller_id}
    if category and category != "Phân loại":
        query["category"] = category
    if provider:
        query["provider"] = provider
        
    cursor = products_collection.find(query)
    results = await cursor.to_list(length=1000)
    
    products = []
    for doc in results:
        doc["id"] = str(doc["_id"])
        doc.pop("_id", None)
        products.append(doc)
        
    try:
        await redis_client.set(cache_key, json.dumps(products), ex=3600)
        print(f"Redis: Đã ghi cache sản phẩm mới cho key {cache_key}")
    except Exception as e:
        print(f"Redis: Lỗi ghi cache: {e}")
        
    return products

# Endpoint lấy danh sách danh mục sản phẩm
@router.get("/categories", response_model=List[str])
async def get_product_categories(seller_id: str = Depends(get_seller_id)):
    cursor = products_collection.find({"sellerId": seller_id})
    results = await cursor.to_list(length=1000)
    categories = {doc.get("category", "") for doc in results if doc.get("category")}
    return sorted(list(categories))

# Endpoint lấy thông tin sản phẩm bằng mã SKU
@router.get("/sku/{sku}", response_model=ProductSchema)
async def get_product_by_sku(sku: str, seller_id: str = Depends(get_seller_id)):
    doc = await products_collection.find_one({"sku": sku.strip(), "sellerId": seller_id})
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy sản phẩm có SKU này")
    doc["id"] = str(doc["_id"])
    return doc

# Endpoint kiểm tra SKU có tồn tại không
@router.get("/sku-check")
async def check_sku_unique(sku: str, exclude_id: Optional[str] = None, seller_id: str = Depends(get_seller_id)):
    query = {"sku": sku.strip(), "sellerId": seller_id}
    if exclude_id:
        query["_id"] = {"$ne": ObjectId(exclude_id) if ObjectId.is_valid(exclude_id) else exclude_id}
    
    doc = await products_collection.find_one(query)
    return {"is_unique": doc is None}


# Endpoint cảnh báo tồn kho thấp (<= 20)
@router.get("/low-stock", response_model=List[ProductSchema])
async def get_low_stock_products(seller_id: str = Depends(get_seller_id)):
    cursor = products_collection.find({"sellerId": seller_id, "stock": {"$lte": 20}})
    results = await cursor.to_list(length=1000)
    items = []
    for doc in results:
        doc["id"] = str(doc["_id"])
        doc.pop("_id", None)
        items.append(doc)
    return items


# Endpoint thống kê sản phẩm bán chậm
@router.get("/slow-moving")
async def get_slow_moving_products(seller_id: str = Depends(get_seller_id)):
    try:
        # Lấy tất cả sản phẩm của người bán
        cursor_p = products_collection.find({"sellerId": seller_id})
        all_products = await cursor_p.to_list(length=1000)
        
        product_map = {}
        for p in all_products:
            p["id"] = str(p["_id"])
            p.pop("_id", None)
            product_map[p["name"]] = p

        # Lấy tất cả đơn hàng đã hoàn thành của người bán
        cursor_o = orders_collection.find({"sellerId": seller_id, "status": "completed"})
        all_orders = await cursor_o.to_list(length=10000)

        # Đếm số lượng bán từ đơn completed
        sales_count = {p["name"]: 0 for p in all_products}
        for doc in all_orders:
            items = doc.get("items", [])
            for item in items:
                name = item.get("productName", "")
                qty = item.get("quantity", 0)
                if name in sales_count:
                    sales_count[name] += qty
                elif name:
                    sales_count[name] = qty

        # Sắp xếp theo số lượng bán (ít nhất lên đầu)
        sorted_sales = sorted(sales_count.items(), key=lambda x: x[1])

        result = []
        for name, sales in sorted_sales:
            p = product_map.get(name)
            result.append({
                "product": p,
                "name": name,
                "sales": sales,
                "sku": p["sku"] if p else "N/A",
                "imageUrl": p["imageUrl"] if p else None
            })
        return result
    except Exception as e:
        print(f"Lỗi lấy sản phẩm bán chậm: {e}")
        raise HTTPException(status_code=500, detail=str(e))


# Lấy chi tiết sản phẩm
@router.get("/{product_id}", response_model=ProductSchema)
async def get_product(product_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(product_id)
    query["sellerId"] = seller_id
    product = await products_collection.find_one(query)
    if not product:
        raise HTTPException(status_code=404, detail="Không tìm thấy sản phẩm")
    product["id"] = str(product["_id"])
    return product

# Endpoint tạo sản phẩm
@router.post("", response_model=ProductSchema)
async def create_product(product: ProductSchema, seller_id: str = Depends(get_seller_id)):
    doc_data = product.dict()
    doc_data.pop("id", None)
    doc_data["sellerId"] = seller_id
    
    result = await products_collection.insert_one(doc_data)
    inserted_id = str(result.inserted_id)
    doc_data["id"] = inserted_id
    
    if product.stock > 0:
        await transactions_collection.insert_one({
            "userId": seller_id,
            "productId": inserted_id,
            "productName": product.name,
            "type": "import",
            "quantity": product.stock,
            "stockAfter": product.stock,
            "priceAtTime": product.price,
            "totalValue": product.stock * product.price,
            "timestamp": datetime.now(timezone.utc),
            "note": "Nhập kho ban đầu khi thêm sản phẩm mới"
        })
        
    await invalidate_products_cache(seller_id)
    return doc_data

# Endpoint cập nhật sản phẩm
@router.put("/{product_id}", response_model=ProductSchema)
async def update_product(product_id: str, product: ProductSchema, seller_id: str = Depends(get_seller_id)):
    doc_data = product.dict()
    doc_data.pop("id", None)
    doc_data["sellerId"] = seller_id
    
    result = await products_collection.update_one(
        {"_id": ObjectId(product_id) if ObjectId.is_valid(product_id) else product_id, "sellerId": seller_id},
        {"$set": doc_data}
    )
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy sản phẩm để cập nhật")
        
    await invalidate_products_cache(seller_id)
    doc_data["id"] = product_id
    return doc_data

# Endpoint xóa sản phẩm
@router.delete("/{product_id}")
async def delete_product(product_id: str, seller_id: str = Depends(get_seller_id)):
    result = await products_collection.delete_one(
        {"_id": ObjectId(product_id) if ObjectId.is_valid(product_id) else product_id, "sellerId": seller_id}
    )
    if result.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy sản phẩm để xóa")
        
    await invalidate_products_cache(seller_id)
    return {"status": "success", "message": "Xóa sản phẩm thành công"}

# Endpoint nhập kho sản phẩm
@router.post("/restock")
async def restock_product(request: RestockRequest, seller_id: str = Depends(get_seller_id)):
    pid = request.productId
    added_qty = request.addedQuantity
    
    product = await products_collection.find_one(
        {"_id": ObjectId(pid) if ObjectId.is_valid(pid) else pid, "sellerId": seller_id}
    )
    if not product:
        raise HTTPException(status_code=404, detail="Không tìm thấy sản phẩm để nhập kho")
        
    current_stock = product.get("stock", 0)
    new_stock = current_stock + added_qty
    
    await products_collection.update_one(
        {"_id": product["_id"]},
        {"$set": {"stock": new_stock}}
    )
    
    await transactions_collection.insert_one({
        "userId": seller_id,
        "productId": pid,
        "productName": product.get("name", "Sản phẩm không tên"),
        "type": "import",
        "quantity": added_qty,
        "stockAfter": new_stock,
        "priceAtTime": product.get("price", 0),
        "totalValue": added_qty * product.get("price", 0),
        "timestamp": datetime.now(timezone.utc),
        "note": "Nhập thêm hàng thủ công"
    })
    
    await invalidate_products_cache(seller_id)
    return {"status": "success", "new_stock": new_stock}

class CartItemSchema(BaseModel):
    productId: str
    quantity: int

class StockUpdateRequest(BaseModel):
    items: List[CartItemSchema]

# Endpoint trừ kho sản phẩm khi bán hàng
@router.post("/decrease-stock")
async def decrease_stock(request: StockUpdateRequest, seller_id: str = Depends(get_seller_id)):
    for item in request.items:
        pid = item.productId
        qty = item.quantity
        
        query = get_id_query(pid)
        query["sellerId"] = seller_id
        product = await products_collection.find_one(query)
        if product:
            current_stock = product.get("stock", 0)
            new_stock = max(0, current_stock - qty)
            
            await products_collection.update_one(
                {"_id": product["_id"]},
                {"$set": {"stock": new_stock}}
            )
            
            # Lưu nhật ký xuất kho bán hàng
            await transactions_collection.insert_one({
                "userId": seller_id,
                "productId": pid,
                "productName": product.get("name", "Không tên"),
                "type": "export",
                "quantity": qty,
                "stockAfter": new_stock,
                "priceAtTime": product.get("price", 0.0),
                "totalValue": qty * product.get("price", 0.0),
                "timestamp": datetime.now(timezone.utc),
                "note": "Xuất kho bán hàng"
            })
            
    await invalidate_products_cache(seller_id)
    return {"status": "success", "message": "Đã trừ kho thành công"}

# Endpoint hoàn sản phẩm về kho
@router.post("/increase-stock")
async def increase_stock(request: StockUpdateRequest, seller_id: str = Depends(get_seller_id)):
    for item in request.items:
        pid = item.productId
        qty = item.quantity
        
        query = get_id_query(pid)
        query["sellerId"] = seller_id
        product = await products_collection.find_one(query)
        if product:
            current_stock = product.get("stock", 0)
            new_stock = current_stock + qty
            
            await products_collection.update_one(
                {"_id": product["_id"]},
                {"$set": {"stock": new_stock}}
            )
            
            # Lưu nhật ký hoàn kho khi hủy đơn
            await transactions_collection.insert_one({
                "userId": seller_id,
                "productId": pid,
                "productName": product.get("name", "Không tên"),
                "type": "import",
                "quantity": qty,
                "stockAfter": new_stock,
                "priceAtTime": product.get("price", 0.0),
                "totalValue": qty * product.get("price", 0.0),
                "timestamp": datetime.now(timezone.utc),
                "note": "Hoàn kho do hủy đơn hàng"
            })
            
    await invalidate_products_cache(seller_id)
    return {"status": "success", "message": "Đã hoàn kho thành công"}

