from fastapi import APIRouter, Depends, HTTPException
from app.core.database import transactions_collection, products_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from app.core.products.router import invalidate_products_cache
from datetime import datetime, timezone
from pydantic import BaseModel
from typing import Optional
import json

router = APIRouter(prefix="/api/transactions")

class TransactionCreateSchema(BaseModel):
    productId: str
    type: str
    quantity: int
    note: Optional[str] = ""

async def invalidate_transactions_cache(seller_id: str):
    try:
        await redis_client.delete(f"transactions:{seller_id}")
        print(f"Redis: Đã xóa cache giao dịch kho của Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi xóa cache giao dịch kho: {e}")

@router.get("")
async def get_transactions(seller_id: str = Depends(get_seller_id)):
    cache_key = f"transactions:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy lịch sử giao dịch từ cache cho Shop {seller_id}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache transactions: {e}")

    cursor = transactions_collection.find({"userId": seller_id}).sort("timestamp", -1)
    results = await cursor.to_list(length=2000)
    transactions = []
    for doc in results:
        doc["id"] = str(doc["_id"])
        doc.pop("_id", None)
        if isinstance(doc.get("timestamp"), datetime):
            doc["timestamp"] = doc["timestamp"].isoformat()
        transactions.append(doc)

    try:
        await redis_client.set(cache_key, json.dumps(transactions), ex=3600)
        print(f"Redis: Đã ghi cache transactions cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi ghi cache transactions: {e}")

    return transactions

@router.post("")
async def create_transaction(data: TransactionCreateSchema, seller_id: str = Depends(get_seller_id)):
    pid = data.productId
    qty = data.quantity
    t_type = data.type.strip().lower()
    
    if t_type not in ["import", "export"]:
        raise HTTPException(status_code=400, detail="Loại giao dịch không hợp lệ (chỉ chấp nhận import hoặc export)")
        
    query = get_id_query(pid)
    query["sellerId"] = seller_id
    
    product = await products_collection.find_one(query)
    if not product:
        raise HTTPException(status_code=404, detail="Không tìm thấy sản phẩm")
        
    current_stock = product.get("stock", 0)
    if t_type == "import":
        new_stock = current_stock + qty
    else:
        new_stock = max(0, current_stock - qty)
        
    # Cập nhật tồn kho sản phẩm
    await products_collection.update_one(
        {"_id": product["_id"]},
        {"$set": {"stock": new_stock}}
    )
    
    # Tạo bản ghi giao dịch kho
    result = await transactions_collection.insert_one({
        "userId": seller_id,
        "productId": pid,
        "productName": product.get("name", "Không tên"),
        "type": t_type,
        "quantity": qty,
        "stockAfter": new_stock,
        "priceAtTime": product.get("price", 0.0),
        "totalValue": qty * product.get("price", 0.0),
        "timestamp": datetime.now(timezone.utc),
        "note": data.note.strip() if data.note else ("Nhập kho thủ công" if t_type == "import" else "Xuất kho thủ công")
    })
    
    await invalidate_products_cache(seller_id)
    await invalidate_transactions_cache(seller_id)
    
    return {"status": "success", "id": str(result.inserted_id), "new_stock": new_stock}

@router.delete("/{transaction_id}")
async def delete_transaction(transaction_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(transaction_id)
    query["userId"] = seller_id
    result = await transactions_collection.delete_one(query)
    if result.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy giao dịch để xóa")
    
    await invalidate_transactions_cache(seller_id)
    return {"status": "success"}
