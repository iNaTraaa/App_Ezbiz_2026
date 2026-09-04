from fastapi import APIRouter, HTTPException, Depends, WebSocket, WebSocketDisconnect, BackgroundTasks
from app.core.database import orders_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from app.core.websocket import manager
import json

from pydantic import BaseModel
from typing import List, Optional
from app.core.database import products_collection, transactions_collection
from app.core.products.router import invalidate_products_cache
import asyncio
from datetime import datetime, timezone, timedelta

router = APIRouter(prefix="/api/orders")
async def invalidate_orders_cache(seller_id: str):
    try:
        await redis_client.delete(f"orders:{seller_id}")
        await redis_client.delete(f"shop_charts_all:{seller_id}")
        for filt in ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"]:
            await redis_client.delete(f"revenue_chart:{seller_id}:{filt}")
            await redis_client.delete(f"product_ranking:{seller_id}:{filt}")
        print(f"Redis: Đã xóa cache đơn hàng và báo cáo phân tích cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi xóa cache đơn hàng/phân tích: {e}")

class OrderItemSchema(BaseModel):
    productId: str
    productName: str
    quantity: int
    price: float

class OrderSchema(BaseModel):
    id: Optional[str] = None
    orderCode: str
    customerId: str
    items: List[OrderItemSchema]
    totalAmount: float
    status: str
    is_printed: bool = False
    payment_method: Optional[str] = "Auto-Generated"
    createdAt: Optional[datetime] = None

@router.websocket("/ws/orders/{seller_id}")
async def websocket_orders_endpoint(websocket: WebSocket, seller_id: str):
    await manager.connect(websocket, seller_id)
    try:
        while True:
            data = await websocket.receive_text()
            print(f"WebSocket: Nhận ping từ Shop {seller_id}: {data}")
    except WebSocketDisconnect:
        manager.disconnect(websocket, seller_id)

def serialize_datetimes(data):
    if isinstance(data, dict):
        return {k: serialize_datetimes(v) for k, v in data.items()}
    elif isinstance(data, list):
        return [serialize_datetimes(v) for v in data]
    elif isinstance(data, datetime):
        return data.isoformat()
    return data

@router.get("", response_model=List[OrderSchema])
async def get_orders(seller_id: str = Depends(get_seller_id)):
    cache_key = f"orders:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy danh sách đơn hàng từ cache cho Shop {seller_id}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache orders: {e}")

    cursor = orders_collection.find({"sellerId": seller_id})
    results = await cursor.to_list(length=1000)
    orders = []
    for doc in results:
        doc["id"] = str(doc["_id"])
        doc.pop("_id", None)
        orders.append(serialize_datetimes(doc))

    try:
        await redis_client.set(cache_key, json.dumps(orders), ex=3600)
        print(f"Redis: Đã ghi cache orders cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi ghi cache orders: {e}")

    return orders

@router.post("")
# async def create_order(order: OrderSchema, seller_id: str = Depends(get_seller_id)):
async def create_order(
    order: OrderSchema,
    background_tasks: BackgroundTasks,
    seller_id: str = Depends(get_seller_id)
):
    doc_data = order.dict()
    doc_data["sellerId"] = seller_id
    doc_data["createdAt"] = datetime.now(timezone.utc)
    
    result = await orders_collection.insert_one(doc_data)
    order_id = str(result.inserted_id)
    
    await invalidate_orders_cache(seller_id)
    
    # Nếu đơn hàng tạo mới đã hoàn thành (bán tại quầy/mang đi thanh toán trực tiếp), đồng bộ doanh thu luôn
    if doc_data.get("status") == "completed":
        from app.analysis.sync_shop_performance import sync_shop_overall_performance
        amount = doc_data.get("totalAmount", 0)
        items = doc_data.get("items", [])
        qty = sum(item.get("quantity", 0) for item in items)
        background_tasks.add_task(sync_shop_overall_performance, seller_id, amount, qty)
        background_tasks.add_task(sync_shop_overall_performance, seller_id)
    
    await manager.broadcast_to_seller(seller_id, {
        "type": "new_order",
        "orderId": order_id,
        "orderCode": order.orderCode
    })
    return {"status": "success", "order_id": order_id}

class OrderStatusUpdate(BaseModel):
    status: str

@router.put("/{order_id}")
async def update_order_status(order_id: str, data: OrderStatusUpdate, background_tasks: BackgroundTasks, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(order_id)
    query["sellerId"] = seller_id
    result = await orders_collection.update_one(query, {"$set": {"status": data.status}})
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn hàng")
    
    await invalidate_orders_cache(seller_id)
    
    # Đồng bộ hiệu suất cửa hàng
    from app.analysis.sync_shop_performance import sync_shop_overall_performance
    order_doc = await orders_collection.find_one(query)
    if data.status == "completed" and order_doc:
        amount = order_doc.get("totalAmount", 0)
        items = order_doc.get("items", [])
        qty = sum(item.get("quantity", 0) for item in items)
        background_tasks.add_task(sync_shop_overall_performance, seller_id, amount, qty)
        background_tasks.add_task(sync_shop_overall_performance, seller_id)
    else:
        background_tasks.add_task(sync_shop_overall_performance, seller_id)
    
    # Gửi tin nhắn qua WebSocket
    await manager.broadcast_to_seller(seller_id, {
        "type": "order_updated",
        "orderId": order_id,
        "status": data.status
    })
    return {"status": "success"}

@router.delete("/{order_id}")
async def delete_order(order_id: str, background_tasks: BackgroundTasks, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(order_id)
    query["sellerId"] = seller_id
    result = await orders_collection.delete_one(query)
    if result.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn hàng để xóa")
        
    await invalidate_orders_cache(seller_id)
    
    # Đồng bộ hiệu suất cửa hàng trong background
    from app.analysis.sync_shop_performance import sync_shop_overall_performance
    background_tasks.add_task(sync_shop_overall_performance, seller_id)
    
    # Gửi tin nhắn qua WebSocket
    await manager.broadcast_to_seller(seller_id, {
        "type": "order_deleted",
        "orderId": order_id
    })
    return {"status": "success"}

@router.get("/{order_id}", response_model=OrderSchema)
async def get_order_by_id(order_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(order_id)
    query["sellerId"] = seller_id
    doc = await orders_collection.find_one(query)
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn hàng")
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    return doc

@router.get("/code/{order_code}", response_model=OrderSchema)
async def get_order_by_code(order_code: str, seller_id: str = Depends(get_seller_id)):
    doc = await orders_collection.find_one({"orderCode": order_code.strip(), "sellerId": seller_id})
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn hàng")
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    return doc

async def auto_cancel_expired_orders():
    """
    Tác vụ nền chạy định kỳ mỗi 60 giây để tự động hủy các đơn hàng chờ xác nhận
    (pending_confirmation) quá 30 phút, đồng thời hoàn trả tồn kho và ghi lịch sử.
    """

    print("Background Task: Khởi động trình tự động hủy đơn hàng quá hạn (30 phút)...")
    while True:
        try:
            # Lấy mốc thời gian quá hạn (30 phút trước)
            expiration_time = datetime.now(timezone.utc) - timedelta(minutes=30)
            
            # Tìm các đơn hàng chưa hoàn thành có trạng thái 'pending_confirmation' và tạo trước expiration_time
            cursor = orders_collection.find({
                "status": "pending_confirmation",
                "createdAt": {"$lt": expiration_time}
            })
            expired_orders = await cursor.to_list(length=100)
            
            for order in expired_orders:
                order_id = order["_id"]
                seller_id = order.get("sellerId")
                order_code = order.get("orderCode", "")
                
                print(f"Background Task: Đang xử lý tự động hủy đơn {order_code} (ID: {order_id})")
                
                # Cập nhật trạng thái đơn hàng sang 'cancelled'
                update_result = await orders_collection.update_one(
                    {"_id": order_id},
                    {"$set": {
                        "status": "cancelled",
                        "cancelled_at": datetime.now(timezone.utc),
                        "cancel_reason": "Tự động hủy: Đơn hàng hết hạn thanh toán sau 30 phút."
                    }}
                )
                
                if update_result.modified_count > 0:
                    # Hoàn tồn kho sản phẩm (nếu có mặt hàng)
                    items = order.get("items", [])
                    if items:
                        for item in items:
                            pid = item.get("productId")
                            qty = item.get("quantity", 0)
                            if not pid or qty <= 0:
                                continue
                            
                            p_query = get_id_query(pid)
                            p_query["sellerId"] = seller_id
                            product = await products_collection.find_one(p_query)
                            if product:
                                current_stock = product.get("stock", 0)
                                new_stock = current_stock + qty
                                
                                await products_collection.update_one(
                                    {"_id": product["_id"]},
                                    {"$set": {"stock": new_stock}}
                                )
                                
                                # Lưu nhật ký hoàn kho do hủy đơn tự động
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
                                    "note": f"Hoàn kho tự động: Hủy đơn quá hạn {order_code}"
                                })
                        
                        # Xóa cache sản phẩm của shop
                        await invalidate_products_cache(seller_id)
                    
                    # Xóa cache đơn hàng của shop
                    await invalidate_orders_cache(seller_id)
                    
                    # Đồng bộ hiệu suất cửa hàng
                    try:
                        from app.analysis.sync_shop_performance import sync_shop_overall_performance
                        await sync_shop_overall_performance(seller_id)
                    except Exception as perf_err:
                        print(f"Lỗi đồng bộ hiệu suất trong auto-cancel: {perf_err}")
                    
                    # Gửi thông báo qua WebSocket đến shop của người bán
                    await manager.broadcast_to_seller(seller_id, {
                        "type": "order_cancelled",
                        "orderId": str(order_id),
                        "orderCode": order_code,
                        "status": "cancelled",
                        "is_auto": True
                    })
                    
                    print(f"Background Task: Hủy thành công đơn hàng {order_code} và hoàn kho.")
                    
        except Exception as e:
            print(f"Background Task Error: Lỗi trong auto_cancel_expired_orders: {e}")
            
        await asyncio.sleep(60)

