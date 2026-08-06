from fastapi import APIRouter, HTTPException, Depends, WebSocket, WebSocketDisconnect, BackgroundTasks
from app.core.database import orders_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from app.core.websocket import manager
import json

async def invalidate_orders_cache(seller_id: str):
    try:
        await redis_client.delete(f"orders:{seller_id}")
        print(f"Redis: Đã xóa cache đơn hàng cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi xóa cache đơn hàng: {e}")
from app.analysis.sync_shop_performance import sync_shop_overall_performance
from pydantic import BaseModel
from typing import List, Optional
from datetime import datetime, timezone

router = APIRouter(prefix="/api/orders")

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
async def create_order(order: OrderSchema, seller_id: str = Depends(get_seller_id)):
    doc_data = order.dict()
    doc_data["sellerId"] = seller_id
    doc_data["createdAt"] = datetime.now(timezone.utc)
    
    result = await orders_collection.insert_one(doc_data)
    order_id = str(result.inserted_id)
    
    await invalidate_orders_cache(seller_id)
    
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
    
    # Đồng bộ hiệu suất cửa hàng trong background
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
