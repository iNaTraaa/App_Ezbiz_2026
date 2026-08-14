import json
import random
from datetime import datetime, timezone
from typing import List, Optional

from fastapi import APIRouter, HTTPException, Depends
from pydantic import BaseModel, Field

from app.core.database import fnb_orders_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from app.core.websocket import manager

router = APIRouter(prefix="/api/fnb/orders")

VALID_STATUSES = ("pending_confirmation", "completed", "cancelled")


async def invalidate_fnb_orders_cache(seller_id: str):
    try:
        await redis_client.delete(f"fnb_orders:{seller_id}")
        print(f"Redis: Đã xoá cache fnb_orders của Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi xoá cache fnb_orders: {e}")


async def generate_fnb_order_code() -> str:
    """
    Sinh mã đơn F&B duy nhất, format EZ{YYMMDDHHMMSS}{2 số random},
    giống pattern trong app/payment/generator.py.
    """
    for _ in range(5):
        now = datetime.now()
        ts = now.strftime("%y%m%d%H%M%S")
        suffix = f"{random.randint(10, 99)}"
        code = f"EZ{ts}{suffix}"
        exists = await fnb_orders_collection.find_one({"orderCode": code})
        if not exists:
            return code
    raise HTTPException(status_code=500, detail="Không thể sinh mã đơn duy nhất, thử lại sau.")


def _serialize(doc: dict) -> dict:
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    return doc


class FnbOrderItemSchema(BaseModel):
    foodItemId: str
    foodItemName: str
    quantity: int = Field(gt=0)
    price: float = Field(ge=0)
    note: Optional[str] = ""


class FnbOrderCreateSchema(BaseModel):
    customerId: Optional[str] = ""
    tableNo: str = Field(min_length=1)
    items: List[FnbOrderItemSchema] = Field(min_length=1)
    notes: Optional[str] = ""


class FnbOrderStatusUpdate(BaseModel):
    status: str


class FnbOrderResponse(BaseModel):
    id: str
    orderCode: str
    sellerId: str
    customerId: Optional[str] = ""
    tableNo: str
    items: List[dict]
    notes: Optional[str] = ""
    totalAmount: float
    status: str
    createdAt: Optional[datetime] = None
    confirmed_at: Optional[datetime] = None
    cancelled_at: Optional[datetime] = None
    payment_method: Optional[str] = None
    payment_details: Optional[dict] = None


# Endpoint lấy danh sách đơn F&B của shop (có cache Redis)
@router.get("", response_model=List[FnbOrderResponse])
async def list_fnb_orders(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_orders:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache fnb_orders: {e}")

    cursor = fnb_orders_collection.find({"sellerId": seller_id})
    results = await cursor.to_list(length=1000)
    orders = [_serialize(doc) for doc in results]

    try:
        await redis_client.set(cache_key, json.dumps(orders, default=str), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache fnb_orders: {e}")

    return orders


# Endpoint lấy chi tiết đơn F&B theo id
@router.get("/{order_id}", response_model=FnbOrderResponse)
async def get_fnb_order_by_id(order_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(order_id)
    query["sellerId"] = seller_id
    doc = await fnb_orders_collection.find_one(query)
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn F&B")
    return _serialize(doc)


# Endpoint lấy chi tiết đơn F&B theo mã đơn
@router.get("/code/{order_code}", response_model=FnbOrderResponse)
async def get_fnb_order_by_code(order_code: str, seller_id: str = Depends(get_seller_id)):
    doc = await fnb_orders_collection.find_one({
        "orderCode": order_code.strip().upper(),
        "sellerId": seller_id
    })
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn F&B với mã này")
    return _serialize(doc)


# Endpoint tạo đơn F&B mới
@router.post("", response_model=FnbOrderResponse)
async def create_fnb_order(data: FnbOrderCreateSchema, seller_id: str = Depends(get_seller_id)):
    # Tính lại totalAmount server-side, không tin tưởng client
    total_amount = 0.0
    serializable_items = []
    for item in data.items:
        line = item.dict()
        line["price"] = float(item.price)
        line["quantity"] = int(item.quantity)
        total_amount += line["price"] * line["quantity"]
        serializable_items.append(line)

    order_code = await generate_fnb_order_code()

    doc = {
        "orderCode": order_code,
        "sellerId": seller_id,
        "customerId": (data.customerId or "").strip(),
        "tableNo": data.tableNo.strip(),
        "items": serializable_items,
        "notes": (data.notes or "").strip(),
        "totalAmount": total_amount,
        "status": "pending_confirmation",
        "createdAt": datetime.now(timezone.utc),
    }

    result = await fnb_orders_collection.insert_one(doc)
    doc["_id"] = result.inserted_id
    await invalidate_fnb_orders_cache(seller_id)

    await manager.broadcast_to_seller(seller_id, {
        "type": "new_fnb_order",
        "orderId": str(result.inserted_id),
        "orderCode": order_code,
    })

    return _serialize(doc)

# Endpoint cập nhật trạng thái đơn F&B
@router.put("/{order_id}", response_model=FnbOrderResponse)
async def update_fnb_order_status(
    order_id: str,
    data: FnbOrderStatusUpdate,
    seller_id: str = Depends(get_seller_id)
):
    if data.status not in VALID_STATUSES:
        raise HTTPException(
            status_code=400,
            detail=f"Trạng thái không hợp lệ. Chỉ chấp nhận: {', '.join(VALID_STATUSES)}"
        )

    query = get_id_query(order_id)
    query["sellerId"] = seller_id

    update_fields: dict = {"status": data.status}
    if data.status == "completed":
        update_fields["confirmed_at"] = datetime.now(timezone.utc)
    elif data.status == "cancelled":
        update_fields["cancelled_at"] = datetime.now(timezone.utc)

    result = await fnb_orders_collection.update_one(query, {"$set": update_fields})
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn F&B")

    await invalidate_fnb_orders_cache(seller_id)
    await manager.broadcast_to_seller(seller_id, {
        "type": "fnb_order_updated",
        "orderId": order_id,
        "status": data.status,
    })

    doc = await fnb_orders_collection.find_one(query)
    return _serialize(doc)

# Endpoint xóa đơn F&B
@router.delete("/{order_id}")
async def delete_fnb_order(order_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(order_id)
    query["sellerId"] = seller_id

    existing = await fnb_orders_collection.find_one(query)
    if not existing:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn F&B để xoá")
    if existing.get("status") == "completed":
        raise HTTPException(
            status_code=400,
            detail="Không thể xoá đơn F&B đã hoàn thành thanh toán"
        )

    await fnb_orders_collection.delete_one(query)
    await invalidate_fnb_orders_cache(seller_id)
    await manager.broadcast_to_seller(seller_id, {
        "type": "fnb_order_cancelled",
        "orderId": order_id,
        "orderCode": existing.get("orderCode", ""),
        "is_auto": False,
    })

    return {"status": "success", "message": "Đã xoá đơn F&B"}
