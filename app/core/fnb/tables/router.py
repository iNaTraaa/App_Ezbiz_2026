import json
from datetime import datetime, timezone
from fastapi import APIRouter, HTTPException, Depends
from pydantic import BaseModel, Field
from typing import List, Optional
from bson import ObjectId

from app.core.database import fnb_tables_collection, fnb_orders_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from app.core.websocket import manager

router = APIRouter(prefix="/api/fnb/tables")

# Schemas
class FnbTableCreate(BaseModel):
    name: str
    seatCount: Optional[int] = 4

class FnbTableUpdate(BaseModel):
    name: Optional[str] = None
    seatCount: Optional[int] = None
    status: Optional[int] = None # 0: empty, 1: occupied, 2: reserved
    activeOrderId: Optional[str] = None

class MoveTableRequest(BaseModel):
    targetTableId: str

class MergeTableRequest(BaseModel):
    targetTableId: str

class FnbTableActiveOrderInfo(BaseModel):
    orderCode: str
    totalAmount: float
    itemCount: int
    createdAt: datetime

class FnbTableResponse(BaseModel):
    id: str
    sellerId: str
    name: str
    seatCount: int
    status: int # 0: empty, 1: occupied, 2: reserved
    activeOrderId: Optional[str] = None
    activeOrder: Optional[FnbTableActiveOrderInfo] = None
    createdAt: Optional[datetime] = None
    updatedAt: Optional[datetime] = None

# Helper
def _serialize(doc: dict) -> dict:
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    if "activeOrderId" in doc and doc["activeOrderId"] is not None:
        doc["activeOrderId"] = str(doc["activeOrderId"])
    return doc

async def invalidate_fnb_tables_cache(seller_id: str):
    try:
        await redis_client.delete(f"fnb_tables:{seller_id}")
        print(f"Redis: Đã xoá cache fnb_tables của Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi xoá cache fnb_tables: {e}")

# API: Lấy danh sách các bàn (kèm thông tin đơn hàng nếu bận)
@router.get("", response_model=List[FnbTableResponse])
async def list_fnb_tables(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_tables:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache fnb_tables: {e}")

    cursor = fnb_tables_collection.find({"sellerId": seller_id})
    results = await cursor.to_list(length=1000)
    
    tables = []
    for doc in results:
        tbl = _serialize(doc)
        active_order_id = tbl.get("activeOrderId")
        # Nếu trạng thái là có khách (1) và có đơn hàng hoạt động
        if active_order_id and tbl.get("status") == 1:
            try:
                order_doc = await fnb_orders_collection.find_one({"_id": ObjectId(active_order_id)})
                if order_doc:
                    tbl["activeOrder"] = {
                        "orderCode": order_doc.get("orderCode", ""),
                        "totalAmount": order_doc.get("totalAmount", 0.0),
                        "itemCount": sum(item.get("quantity", 0) for item in order_doc.get("items", [])),
                        "createdAt": order_doc.get("createdAt")
                    }
            except Exception as e:
                print(f"Error querying active order {active_order_id}: {e}")
        tables.append(tbl)

    # Đưa danh sách bàn vào cache 1 giờ
    try:
        await redis_client.set(cache_key, json.dumps(tables, default=str), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache fnb_tables: {e}")

    return tables

# API: Tạo bàn mới
@router.post("", response_model=FnbTableResponse)
async def create_fnb_table(data: FnbTableCreate, seller_id: str = Depends(get_seller_id)):
    name_clean = data.name.strip()
    if not name_clean:
        raise HTTPException(status_code=400, detail="Tên bàn không được để trống")

    # Kiểm tra trùng tên bàn
    exist = await fnb_tables_collection.find_one({"name": name_clean, "sellerId": seller_id})
    if exist:
        raise HTTPException(status_code=400, detail="Bàn này đã tồn tại")

    now = datetime.now(timezone.utc)
    doc = {
        "name": name_clean,
        "sellerId": seller_id,
        "seatCount": data.seatCount,
        "status": 0, # Bàn trống mặc định
        "activeOrderId": None,
        "createdAt": now,
        "updatedAt": now
    }
    result = await fnb_tables_collection.insert_one(doc)
    doc["_id"] = result.inserted_id

    await invalidate_fnb_tables_cache(seller_id)
    await manager.broadcast_to_seller(seller_id, {"type": "fnb_tables_updated"})

    return _serialize(doc)

# API: Cập nhật thông tin bàn
@router.put("/{table_id}", response_model=FnbTableResponse)
async def update_fnb_table(table_id: str, data: FnbTableUpdate, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(table_id)
    query["sellerId"] = seller_id

    # Lấy các trường cần cập nhật
    update_data = {k: v for k, v in data.dict(exclude_unset=True).items() if v is not None}
    if not update_data:
        raise HTTPException(status_code=400, detail="Không có trường nào để cập nhật")
    
    update_data["updatedAt"] = datetime.now(timezone.utc)

    # Ép kiểu activeOrderId sang ObjectId nếu có gửi lên
    if "activeOrderId" in update_data and update_data["activeOrderId"]:
        try:
            update_data["activeOrderId"] = ObjectId(update_data["activeOrderId"])
        except:
            pass

    result = await fnb_tables_collection.update_one(query, {"$set": update_data})
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn để cập nhật")

    await invalidate_fnb_tables_cache(seller_id)
    await manager.broadcast_to_seller(seller_id, {"type": "fnb_tables_updated"})

    doc = await fnb_tables_collection.find_one(query)
    return _serialize(doc)

# API: Xóa bàn
@router.delete("/{table_id}")
async def delete_fnb_table(table_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(table_id)
    query["sellerId"] = seller_id

    # Đảm bảo bàn không bận trước khi xóa
    table = await fnb_tables_collection.find_one(query)
    if not table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn để xóa")
    if table.get("status") == 1:
        raise HTTPException(status_code=400, detail="Không thể xóa bàn đang có khách ngồi")

    await fnb_tables_collection.delete_one(query)
    await invalidate_fnb_tables_cache(seller_id)
    await manager.broadcast_to_seller(seller_id, {"type": "fnb_tables_updated"})

    return {"status": "success", "message": "Đã xóa bàn phục vụ"}

# API: Chuyển bàn (chuyển đơn từ bàn nguồn sang bàn đích trống)
@router.post("/{source_table_id}/move", response_model=FnbTableResponse)
async def move_fnb_table(source_table_id: str, request: MoveTableRequest, seller_id: str = Depends(get_seller_id)):
    query_src = get_id_query(source_table_id)
    query_src["sellerId"] = seller_id

    source_table = await fnb_tables_collection.find_one(query_src)
    if not source_table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn nguồn")
    
    if source_table.get("status") != 1 or not source_table.get("activeOrderId"):
        raise HTTPException(status_code=400, detail="Bàn nguồn hiện không có khách hoặc không có đơn hàng đang hoạt động")

    target_table_id = request.targetTableId
    query_tgt = get_id_query(target_table_id)
    query_tgt["sellerId"] = seller_id

    target_table = await fnb_tables_collection.find_one(query_tgt)
    if not target_table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn đích")

    if target_table.get("status") != 0:
        raise HTTPException(status_code=400, detail="Bàn đích hiện không trống. Vui lòng chọn bàn trống để chuyển.")

    active_order_id = source_table["activeOrderId"]
    now = datetime.now(timezone.utc)

    # Cập nhật mã bàn trong đơn hàng
    await fnb_orders_collection.update_one(
        {"_id": ObjectId(active_order_id), "sellerId": seller_id},
        {"$set": {"tableNo": target_table["name"]}}
    )

    # Cập nhật bàn đích thành có khách
    await fnb_tables_collection.update_one(
        {"_id": target_table["_id"]},
        {"$set": {
            "status": 1,
            "activeOrderId": active_order_id,
            "updatedAt": now
        }}
    )

    # Trả bàn nguồn về trạng thái trống
    await fnb_tables_collection.update_one(
        {"_id": source_table["_id"]},
        {"$set": {
            "status": 0,
            "activeOrderId": None,
            "updatedAt": now
        }}
    )

    # Dọn cache và bắn socket
    await invalidate_fnb_tables_cache(seller_id)
    try:
        # Xóa thêm cache đơn hàng F&B do có đổi số bàn trong đơn hàng
        await redis_client.delete(f"fnb_orders:{seller_id}")
    except:
        pass

    await manager.broadcast_to_seller(seller_id, {"type": "fnb_tables_updated"})

    # Trả về thông tin bàn đích sau khi chuyển thành công
    updated_target = await fnb_tables_collection.find_one(query_tgt)
    return _serialize(updated_target)

# API: Ghép bàn (Gộp đơn hàng từ bàn nguồn vào bàn đích)
@router.post("/{source_table_id}/merge")
async def merge_fnb_table(source_table_id: str, request: MergeTableRequest, seller_id: str = Depends(get_seller_id)):
    query_src = get_id_query(source_table_id)
    query_src["sellerId"] = seller_id

    source_table = await fnb_tables_collection.find_one(query_src)
    if not source_table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn nguồn")
    if source_table.get("status") != 1 or not source_table.get("activeOrderId"):
        raise HTTPException(status_code=400, detail="Bàn nguồn không có khách hoặc không có đơn hàng đang hoạt động")

    target_table_id = request.targetTableId
    query_tgt = get_id_query(target_table_id)
    query_tgt["sellerId"] = seller_id

    target_table = await fnb_tables_collection.find_one(query_tgt)
    if not target_table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn đích")
    if target_table.get("status") != 1 or not target_table.get("activeOrderId"):
        raise HTTPException(status_code=400, detail="Bàn đích phải là bàn đang bận và có đơn hàng hoạt động để tiến hành gộp")

    src_order_id = source_table["activeOrderId"]
    tgt_order_id = target_table["activeOrderId"]

    if str(src_order_id) == str(tgt_order_id):
        raise HTTPException(status_code=400, detail="Hai bàn này đã liên kết với cùng một đơn hàng")

    src_order = await fnb_orders_collection.find_one({"_id": ObjectId(src_order_id)})
    tgt_order = await fnb_orders_collection.find_one({"_id": ObjectId(tgt_order_id)})

    if not src_order or not tgt_order:
        raise HTTPException(status_code=404, detail="Không tìm thấy thông tin đơn hàng của bàn")

    # Tiến hành gộp các món ăn
    merged_items = list(tgt_order.get("items", []))
    for src_item in src_order.get("items", []):
        food_id = src_item.get("foodItemId")
        note = src_item.get("note", "").strip()
        
        # Tìm xem món đó có trong bàn đích chưa
        found = False
        for tgt_item in merged_items:
            if tgt_item.get("foodItemId") == food_id and tgt_item.get("note", "").strip() == note:
                tgt_item["quantity"] = tgt_item.get("quantity", 0) + src_item.get("quantity", 0)
                found = True
                break
        
        if not found:
            merged_items.append(src_item)

    # Tính lại tổng số tiền
    new_total = sum(float(item.get("price", 0.0)) * int(item.get("quantity", 0)) for item in merged_items)
    
    # Cập nhật số bàn tổng hợp trong bill (ví dụ: Bàn 4 + Bàn 3)
    new_table_no = tgt_order.get("tableNo", "").strip()
    src_table_name = src_order.get("tableNo", "").strip()
    if src_table_name not in new_table_no:
        new_table_no = f"{new_table_no} + {src_table_name}"

    now = datetime.now(timezone.utc)

    # Cập nhật đơn hàng đích
    await fnb_orders_collection.update_one(
        {"_id": ObjectId(tgt_order_id)},
        {"$set": {
            "items": merged_items,
            "totalAmount": new_total,
            "tableNo": new_table_no
        }}
    )

    # Hủy đơn hàng nguồn với lí do gộp bàn
    await fnb_orders_collection.update_one(
        {"_id": ObjectId(src_order_id)},
        {"$set": {
            "status": "cancelled",
            "cancelled_at": now,
            "cancel_reason": f"Hệ thống tự động hủy: Gộp bàn vào {target_table['name']}"
        }}
    )

    # Trả bàn nguồn về trạng thái trống
    await fnb_tables_collection.update_one(
        {"_id": source_table["_id"]},
        {"$set": {
            "status": 0,
            "activeOrderId": None,
            "updatedAt": now
        }}
    )

    # Xóa cache và thông báo
    await invalidate_fnb_tables_cache(seller_id)
    try:
        await redis_client.delete(f"fnb_orders:{seller_id}")
    except:
        pass

    await manager.broadcast_to_seller(seller_id, {"type": "fnb_tables_updated"})

    return {"status": "success", "message": "Gộp bàn thành công", "targetTable": target_table["name"]}
