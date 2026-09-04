import json
import random
from datetime import datetime, timezone
from typing import List, Optional

from fastapi import APIRouter, HTTPException, Depends, BackgroundTasks
from pydantic import BaseModel, Field

from bson import ObjectId
from app.core.database import fnb_orders_collection, fnb_tables_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from app.core.websocket import manager
from app.core.fnb.tables.router import invalidate_fnb_tables_cache
from app.analysis.sync_fnb_performance import sync_fnb_overall_performance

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


async def release_tables_for_order(order_id: str, seller_id: str, order_doc: Optional[dict] = None):
    now_time = datetime.now(timezone.utc)

    # Tìm đơn hàng nếu chưa truyền order_doc
    if not order_doc and order_id:
        try:
            if ObjectId.is_valid(str(order_id)):
                order_doc = await fnb_orders_collection.find_one({"_id": ObjectId(order_id)})
            else:
                order_doc = await fnb_orders_collection.find_one({"orderCode": str(order_id)})
        except Exception as e:
            print(f"Lỗi tìm đơn hàng khi giải phóng bàn: {e}")

    # Xây dựng danh sách các bộ lọc tìm kiếm bàn
    or_filters = []
    if order_id:
        id_conditions = [str(order_id)]
        if ObjectId.is_valid(str(order_id)):
            id_conditions.append(ObjectId(order_id))
        or_filters.append({"activeOrderId": {"$in": id_conditions}})

    # Quét cả tên các bàn được kết hợp trong tableNo (ví dụ: "Bàn 1 + Bàn 2")
    if order_doc and order_doc.get("tableNo"):
        table_no_str = str(order_doc.get("tableNo", "")).strip()
        if table_no_str:
            table_names = [name.strip() for name in table_no_str.split("+") if name.strip()]
            if table_names:
                or_filters.append({"name": {"$in": table_names}})

    if not or_filters:
        return

    tables = await fnb_tables_collection.find({
        "$or": or_filters,
        "sellerId": seller_id
    }).to_list(200)

    table_ids_to_clear = set(str(t["_id"]) for t in tables)
    for t in tables:
        t_id_str = str(t["_id"])
        children = await fnb_tables_collection.find({"parentTableId": t_id_str, "sellerId": seller_id}).to_list(100)
        for child in children:
            table_ids_to_clear.add(str(child["_id"]))

    if table_ids_to_clear:
        obj_ids = [ObjectId(tid) for tid in table_ids_to_clear if ObjectId.is_valid(tid)]
        await fnb_tables_collection.update_many(
            {"_id": {"$in": obj_ids}},
            {"$set": {
                "status": 0,
                "activeOrderId": None,
                "parentTableId": None,
                "updatedAt": now_time
            }}
        )
    await invalidate_fnb_tables_cache(seller_id)
    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))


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

    table_name = data.tableNo.strip()
    existing_table = None
    existing_order = None

    if table_name:
        # Tìm bàn tương ứng
        existing_table = await fnb_tables_collection.find_one({"name": table_name, "sellerId": seller_id})
        if existing_table:
            # Nếu bàn này là bàn phụ đang ghép vào bàn khác, lấy thông tin bàn chính
            if existing_table.get("parentTableId"):
                parent_table = await fnb_tables_collection.find_one({
                    "_id": ObjectId(existing_table["parentTableId"]),
                    "sellerId": seller_id
                })
                if parent_table:
                    existing_table = parent_table

            if existing_table.get("status") == 1 and existing_table.get("activeOrderId"):
                # Nếu bàn bận và có đơn hàng hoạt động, tìm đơn hàng đó
                active_order_id = existing_table.get("activeOrderId")
                try:
                    existing_order = await fnb_orders_collection.find_one({
                        "_id": ObjectId(active_order_id),
                        "sellerId": seller_id,
                        "status": "pending_confirmation" # Chỉ gộp vào đơn chưa thanh toán/hoàn thành
                    })
                except Exception as e:
                    print(f"Lỗi tìm đơn hàng hoạt động của bàn: {e}")

    if existing_order:
        # GỘP MÓN VÀO ĐƠN HÀNG ĐANG HOẠT ĐỘNG
        merged_items = list(existing_order.get("items", []))
        for new_item in serializable_items:
            food_id = new_item.get("foodItemId")
            note = new_item.get("note", "").strip()
            
            found = False
            for ext_item in merged_items:
                if ext_item.get("foodItemId") == food_id and ext_item.get("note", "").strip() == note:
                    ext_item["quantity"] = ext_item.get("quantity", 0) + new_item.get("quantity", 0)
                    found = True
                    break
            if not found:
                merged_items.append(new_item)

        # Tính lại tổng tiền
        new_total = sum(float(item.get("price", 0.0)) * int(item.get("quantity", 0)) for item in merged_items)

        # Cập nhật đơn hàng cũ
        await fnb_orders_collection.update_one(
            {"_id": existing_order["_id"]},
            {"$set": {
                "items": merged_items,
                "totalAmount": new_total,
                "notes": (data.notes or "").strip() if data.notes else existing_order.get("notes", "")
            }}
        )
        
        # Cập nhật thời gian update của bàn
        await fnb_tables_collection.update_one(
            {"_id": existing_table["_id"]},
            {"$set": {"updatedAt": datetime.now(timezone.utc)}}
        )

        await invalidate_fnb_orders_cache(seller_id)
        await invalidate_fnb_tables_cache(seller_id)

        # Tải lại doc đã cập nhật để trả về
        updated_order = await fnb_orders_collection.find_one({"_id": existing_order["_id"]})
        
        # Bắn socket thông báo cập nhật qua Redis Pub/Sub
        await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))
        await redis_client.publish(f"ws_events:{seller_id}", json.dumps({
            "type": "fnb_order_updated",
            "orderId": str(existing_order["_id"]),
            "status": existing_order["status"]
        }))

        return _serialize(updated_order)

    else:
        # TẠO ĐƠN HÀNG MỚI (Bàn trống hoặc mang đi)
        order_code = await generate_fnb_order_code()

        doc = {
            "orderCode": order_code,
            "sellerId": seller_id,
            "customerId": (data.customerId or "").strip(),
            "tableNo": table_name,
            "items": serializable_items,
            "notes": (data.notes or "").strip(),
            "totalAmount": total_amount,
            "status": "pending_confirmation",
            "createdAt": datetime.now(timezone.utc),
        }

        result = await fnb_orders_collection.insert_one(doc)
        doc["_id"] = result.inserted_id
        await invalidate_fnb_orders_cache(seller_id)

        # Cập nhật trạng thái bàn chính & bàn con thành có khách (1) và gắn activeOrderId
        if table_name and existing_table:
            primary_id = existing_table["_id"]
            now_time = datetime.now(timezone.utc)
            
            await fnb_tables_collection.update_one(
                {"_id": primary_id},
                {"$set": {
                    "status": 1,
                    "activeOrderId": result.inserted_id,
                    "updatedAt": now_time
                }}
            )
            await fnb_tables_collection.update_many(
                {"parentTableId": str(primary_id), "sellerId": seller_id},
                {"$set": {
                    "status": 1,
                    "activeOrderId": result.inserted_id,
                    "updatedAt": now_time
                }}
            )
            await invalidate_fnb_tables_cache(seller_id)

        await redis_client.publish(f"ws_events:{seller_id}", json.dumps({
            "type": "new_fnb_order",
            "orderId": str(result.inserted_id),
            "orderCode": order_code,
        }))
        await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))

        return _serialize(doc)

# Endpoint cập nhật trạng thái đơn F&B
@router.put("/{order_id}", response_model=FnbOrderResponse)
async def update_fnb_order_status(
    order_id: str,
    data: FnbOrderStatusUpdate,
    background_tasks: BackgroundTasks,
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

    # Nếu hoàn thành hoặc hủy đơn hàng, giải phóng tất cả bàn liên quan về trạng thái trống (0)
    if data.status in ("completed", "cancelled"):
        await release_tables_for_order(order_id, seller_id)
        order_doc = await fnb_orders_collection.find_one(query)
        if data.status == "completed" and order_doc:
            amount = order_doc.get("totalAmount", 0)
            items = order_doc.get("items", [])
            qty = sum(item.get("quantity", 0) for item in items)
            from app.queue.enqueue import enqueue_job
            await enqueue_job("sync_fnb_performance_job", seller_id, amount, qty)
            await enqueue_job("sync_fnb_performance_job", seller_id)
        else:
            from app.queue.enqueue import enqueue_job
            await enqueue_job("sync_fnb_performance_job", seller_id)

    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({
        "type": "fnb_order_updated",
        "orderId": order_id,
        "status": data.status,
    }))

    doc = await fnb_orders_collection.find_one(query)
    return _serialize(doc)

# Endpoint xóa đơn F&B
@router.delete("/{order_id}")
async def delete_fnb_order(
    order_id: str,
    seller_id: str = Depends(get_seller_id)
):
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

    # Giải phóng tất cả bàn liên quan về trống (0) khi đơn hàng bị xóa
    await release_tables_for_order(order_id, seller_id)
    from app.queue.enqueue import enqueue_job
    await enqueue_job("sync_fnb_performance_job", seller_id)

    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({
        "type": "fnb_order_cancelled",
        "orderId": order_id,
        "orderCode": existing.get("orderCode", ""),
        "is_auto": False,
    }))

    return {"status": "success", "message": "Đã xoá đơn F&B"}
