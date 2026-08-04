from fastapi import APIRouter, HTTPException, Depends, WebSocket, WebSocketDisconnect
from app.core.database import orders_collection
from app.core.utils import get_seller_id
from app.core.websocket import manager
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
    orderCode: str
    customerId: str
    items: List[OrderItemSchema]
    totalAmount: float
    status: str
    is_printed: bool = False
    payment_method: Optional[str] = "Auto-Generated"

@router.websocket("/ws/orders/{seller_id}")
async def websocket_orders_endpoint(websocket: WebSocket, seller_id: str):
    await manager.connect(websocket, seller_id)
    try:
        while True:
            data = await websocket.receive_text()
            print(f"WebSocket: Nhận ping từ Shop {seller_id}: {data}")
    except WebSocketDisconnect:
        manager.disconnect(websocket, seller_id)

@router.get("", response_model=List[OrderSchema])
async def get_orders(seller_id: str = Depends(get_seller_id)):
    cursor = orders_collection.find({"sellerId": seller_id})
    results = await cursor.to_list(length=1000)
    orders = []
    for doc in results:
        doc["id"] = str(doc["_id"])
        orders.append(doc)
    return orders

@router.post("")
async def create_order(order: OrderSchema, seller_id: str = Depends(get_seller_id)):
    doc_data = order.dict()
    doc_data["sellerId"] = seller_id
    doc_data["createdAt"] = datetime.now(timezone.utc)
    
    result = await orders_collection.insert_one(doc_data)
    order_id = str(result.inserted_id)
    
    await manager.broadcast_to_seller(seller_id, {
        "type": "new_order",
        "orderId": order_id,
        "orderCode": order.orderCode
    })
    return {"status": "success", "order_id": order_id}
