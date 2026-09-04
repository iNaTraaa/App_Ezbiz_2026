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
    parentTableId: Optional[str] = None

class MoveTableRequest(BaseModel):
    targetTableId: str

class MergeTableRequest(BaseModel):
    targetTableId: str

class ReleaseTableRequest(BaseModel):
    forceCancelOrder: Optional[bool] = False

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
    parentTableId: Optional[str] = None
    parentTableName: Optional[str] = None
    mergedTableNames: Optional[List[str]] = None
    createdAt: Optional[datetime] = None
    updatedAt: Optional[datetime] = None

# Helper
def _serialize(doc: dict) -> dict:
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    if "activeOrderId" in doc and doc["activeOrderId"] is not None:
        doc["activeOrderId"] = str(doc["activeOrderId"])
    if "parentTableId" in doc and doc["parentTableId"] is not None:
        doc["parentTableId"] = str(doc["parentTableId"])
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
    
    raw_tables_by_id = {str(d["_id"]): d for d in results}
    merged_children_map = {} # parent_id -> list of child table names

    for d in results:
        p_id = d.get("parentTableId")
        if p_id:
            p_id_str = str(p_id)
            if p_id_str not in merged_children_map:
                merged_children_map[p_id_str] = []
            merged_children_map[p_id_str].append(d.get("name", ""))

    tables = []
    for doc in results:
        tbl = _serialize(doc)
        table_id = tbl["id"]
        
        # Nhãn tên bàn cha nếu đây là bàn phụ
        if tbl.get("parentTableId"):
            parent_doc = raw_tables_by_id.get(tbl["parentTableId"])
            if parent_doc:
                tbl["parentTableName"] = parent_doc.get("name")
        
        # Danh sách tên bàn con ghép vào nếu đây là bàn chính
        if table_id in merged_children_map:
            tbl["mergedTableNames"] = merged_children_map[table_id]

        active_order_id = tbl.get("activeOrderId")
        # Nếu chưa có activeOrderId trực tiếp nhưng có parentTableId, lấy activeOrderId của bàn cha
        if not active_order_id and tbl.get("parentTableId"):
            parent_doc = raw_tables_by_id.get(tbl["parentTableId"])
            if parent_doc:
                active_order_id = parent_doc.get("activeOrderId")
                if active_order_id:
                    tbl["activeOrderId"] = str(active_order_id)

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
        "parentTableId": None,
        "createdAt": now,
        "updatedAt": now
    }
    result = await fnb_tables_collection.insert_one(doc)
    doc["_id"] = result.inserted_id

    await invalidate_fnb_tables_cache(seller_id)
    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))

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
    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))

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
    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))

    return {"status": "success", "message": "Đã xóa bàn phục vụ"}

# API: Chuyển bàn (chuyển đơn/khách từ bàn nguồn sang bàn đích trống)
@router.post("/{source_table_id}/move", response_model=FnbTableResponse)
async def move_fnb_table(source_table_id: str, request: MoveTableRequest, seller_id: str = Depends(get_seller_id)):
    if source_table_id == request.targetTableId:
        raise HTTPException(status_code=400, detail="Không thể chuyển bàn tới chính nó")

    query_src = get_id_query(source_table_id)
    query_src["sellerId"] = seller_id

    source_table = await fnb_tables_collection.find_one(query_src)
    if not source_table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn nguồn")
    
    if source_table.get("status") != 1:
        raise HTTPException(status_code=400, detail="Bàn nguồn hiện không có khách ngồi")

    target_table_id = request.targetTableId
    query_tgt = get_id_query(target_table_id)
    query_tgt["sellerId"] = seller_id

    target_table = await fnb_tables_collection.find_one(query_tgt)
    if not target_table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn đích")

    if target_table.get("status") != 0:
        raise HTTPException(status_code=400, detail="Bàn đích hiện không trống. Vui lòng chọn bàn trống để chuyển.")

    active_order_id = source_table.get("activeOrderId")
    parent_table_id = source_table.get("parentTableId")
    now = datetime.now(timezone.utc)

    # Nếu bàn nguồn có đơn hàng hoạt động, cập nhật lại số bàn trong đơn hàng
    if active_order_id:
        order_doc = await fnb_orders_collection.find_one({"_id": ObjectId(active_order_id)})
        if order_doc:
            old_table_no = order_doc.get("tableNo", "").strip()
            src_name = source_table.get("name", "").strip()
            tgt_name = target_table.get("name", "").strip()
            
            if src_name in old_table_no:
                new_table_no = old_table_no.replace(src_name, tgt_name)
            else:
                new_table_no = tgt_name

            await fnb_orders_collection.update_one(
                {"_id": order_doc["_id"]},
                {"$set": {"tableNo": new_table_no}}
            )

    # Cập nhật bàn đích thành bận, kế thừa activeOrderId và parentTableId từ bàn nguồn
    tgt_update = {
        "status": 1,
        "activeOrderId": active_order_id,
        "parentTableId": parent_table_id,
        "updatedAt": now
    }
    await fnb_tables_collection.update_one({"_id": target_table["_id"]}, {"$set": tgt_update})

    # Nếu bàn nguồn trước đó có các bàn phụ ghép vào nó (bàn nguồn là bàn chính)
    # Chuyển parentTableId của các bàn phụ đó sang trỏ về bàn đích mới
    await fnb_tables_collection.update_many(
        {"parentTableId": str(source_table["_id"]), "sellerId": seller_id},
        {"$set": {
            "parentTableId": str(target_table["_id"]),
            "activeOrderId": active_order_id,
            "updatedAt": now
        }}
    )

    # Trả bàn nguồn về trạng thái bàn trống (status = 0)
    await fnb_tables_collection.update_one(
        {"_id": source_table["_id"]},
        {"$set": {
            "status": 0,
            "activeOrderId": None,
            "parentTableId": None,
            "updatedAt": now
        }}
    )

    # Dọn cache và bắn socket
    await invalidate_fnb_tables_cache(seller_id)
    try:
        await redis_client.delete(f"fnb_orders:{seller_id}")
    except:
        pass

    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))

    # Trả về thông tin bàn đích sau khi chuyển thành công
    updated_target = await fnb_tables_collection.find_one(query_tgt)
    return _serialize(updated_target)

# Endpoint Ghép bàn (Liên kết bàn hoặc gộp đơn hàng từ bàn nguồn vào bàn đích)
@router.post("/{source_table_id}/merge")
async def merge_fnb_table(source_table_id: str, request: MergeTableRequest, seller_id: str = Depends(get_seller_id)):
    if source_table_id == request.targetTableId:
        raise HTTPException(status_code=400, detail="Không thể ghép bàn với chính nó")

    query_src = get_id_query(source_table_id)
    query_src["sellerId"] = seller_id

    source_table = await fnb_tables_collection.find_one(query_src)
    if not source_table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn nguồn")

    target_table_id = request.targetTableId
    query_tgt = get_id_query(target_table_id)
    query_tgt["sellerId"] = seller_id

    target_table = await fnb_tables_collection.find_one(query_tgt)
    if not target_table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn đích")

    if source_table.get("parentTableId") == str(target_table["_id"]):
        raise HTTPException(status_code=400, detail="Bàn này đã được ghép vào bàn đích từ trước")

    src_order_id = source_table.get("activeOrderId")
    tgt_order_id = target_table.get("activeOrderId")

    if src_order_id and tgt_order_id and str(src_order_id) == str(tgt_order_id):
        raise HTTPException(status_code=400, detail="Hai bàn này đã liên kết với cùng một đơn hàng")

    now = datetime.now(timezone.utc)
    final_order_id = None

    # Cả 2 bàn đều đã có đơn hàng (Gộp món)
    if src_order_id and tgt_order_id:
        src_order = await fnb_orders_collection.find_one({"_id": ObjectId(src_order_id)})
        tgt_order = await fnb_orders_collection.find_one({"_id": ObjectId(tgt_order_id)})

        if not src_order or not tgt_order:
            raise HTTPException(status_code=404, detail="Không tìm thấy thông tin đơn hàng của bàn")

        merged_items = list(tgt_order.get("items", []))
        for src_item in src_order.get("items", []):
            food_id = src_item.get("foodItemId")
            note = src_item.get("note", "").strip()
            
            found = False
            for tgt_item in merged_items:
                if tgt_item.get("foodItemId") == food_id and tgt_item.get("note", "").strip() == note:
                    tgt_item["quantity"] = tgt_item.get("quantity", 0) + src_item.get("quantity", 0)
                    found = True
                    break
            
            if not found:
                merged_items.append(src_item)

        new_total = sum(float(item.get("price", 0.0)) * int(item.get("quantity", 0)) for item in merged_items)
        
        new_table_no = tgt_order.get("tableNo", "").strip()
        src_table_name = source_table.get("name", "").strip()
        if src_table_name not in new_table_no:
            new_table_no = f"{new_table_no} + {src_table_name}"

        await fnb_orders_collection.update_one(
            {"_id": ObjectId(tgt_order_id)},
            {"$set": {
                "items": merged_items,
                "totalAmount": new_total,
                "tableNo": new_table_no
            }}
        )

        await fnb_orders_collection.update_one(
            {"_id": ObjectId(src_order_id)},
            {"$set": {
                "status": "cancelled",
                "cancelled_at": now,
                "cancel_reason": f"Hệ thống tự động hủy: Gộp bàn vào {target_table['name']}"
            }}
        )

        final_order_id = ObjectId(tgt_order_id)

    # Bàn nguồn có đơn hàng, Bàn đích chưa có đơn hàng
    elif src_order_id and not tgt_order_id:
        src_order = await fnb_orders_collection.find_one({"_id": ObjectId(src_order_id)})
        if src_order:
            new_table_no = f"{target_table['name']} + {source_table['name']}"
            await fnb_orders_collection.update_one(
                {"_id": ObjectId(src_order_id)},
                {"$set": {"tableNo": new_table_no}}
            )
        final_order_id = ObjectId(src_order_id)

    # Bàn đích có đơn hàng, Bàn nguồn chưa có đơn hàng
    elif not src_order_id and tgt_order_id:
        final_order_id = ObjectId(tgt_order_id)

    # Cả 2 bàn đều chưa có đơn hàng (Ghép bàn trống)
    else:
        final_order_id = None

    # Cập nhật bàn đích (Bàn chính) thành bận
    tgt_update = {"status": 1, "updatedAt": now}
    if final_order_id:
        tgt_update["activeOrderId"] = final_order_id
    await fnb_tables_collection.update_one({"_id": target_table["_id"]}, {"$set": tgt_update})

    # Cập nhật bàn nguồn (Bàn phụ) thành bận và lưu parentTableId trỏ tới bàn đích
    src_update = {
        "status": 1,
        "parentTableId": str(target_table["_id"]),
        "updatedAt": now
    }
    if final_order_id:
        src_update["activeOrderId"] = final_order_id
    await fnb_tables_collection.update_one({"_id": source_table["_id"]}, {"$set": src_update})

    # Nếu bàn nguồn trước đó có các bàn con khác ghép vào nó, chuyển parentTableId của các bàn con đó sang bàn đích
    await fnb_tables_collection.update_many(
        {"parentTableId": str(source_table["_id"]), "sellerId": seller_id},
        {"$set": {
            "parentTableId": str(target_table["_id"]),
            "activeOrderId": final_order_id,
            "updatedAt": now
        }}
    )

    # Xóa cache và thông báo
    await invalidate_fnb_tables_cache(seller_id)
    try:
        await redis_client.delete(f"fnb_orders:{seller_id}")
    except:
        pass

    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))

    return {"status": "success", "message": f"Đã ghép {source_table['name']} vào {target_table['name']}", "targetTable": target_table["name"]}

# Endpoint: Tách bàn (Hủy ghép bàn)
@router.post("/{table_id}/unmerge")
async def unmerge_fnb_table(table_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(table_id)
    query["sellerId"] = seller_id

    table = await fnb_tables_collection.find_one(query)
    if not table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn")

    now = datetime.now(timezone.utc)

    # Nếu bàn này là bàn phụ (được ghép vào bàn khác)
    if table.get("parentTableId"):
        await fnb_tables_collection.update_one(
            {"_id": table["_id"]},
            {"$set": {
                "status": 0,
                "activeOrderId": None,
                "parentTableId": None,
                "updatedAt": now
            }}
        )
    else:
        # Nếu đây là bàn chính, tách tất cả các bàn phụ đang ghép vào nó
        children = await fnb_tables_collection.find({"parentTableId": str(table["_id"]), "sellerId": seller_id}).to_list(100)
        if not children:
            raise HTTPException(status_code=400, detail="Bàn này hiện không có bàn nào ghép cùng")

        for child in children:
            await fnb_tables_collection.update_one(
                {"_id": child["_id"]},
                {"$set": {
                    "status": 0,
                    "activeOrderId": None,
                    "parentTableId": None,
                    "updatedAt": now
                }}
            )

    await invalidate_fnb_tables_cache(seller_id)
    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))

    return {"status": "success", "message": "Đã tách ghép bàn thành công"}

# Endpoint: Giải phóng bàn (chuyển status về 0)
@router.post("/{table_id}/release")
async def release_fnb_table(
    table_id: str,
    request: Optional[ReleaseTableRequest] = None,
    seller_id: str = Depends(get_seller_id)
):
    query = get_id_query(table_id)
    query["sellerId"] = seller_id

    table = await fnb_tables_collection.find_one(query)
    if not table:
        raise HTTPException(status_code=404, detail="Không tìm thấy bàn")

    now = datetime.now(timezone.utc)
    force = request.forceCancelOrder if request else False
    active_order_id = table.get("activeOrderId")

    # Nếu bàn đang có đơn hàng chưa hoàn tất
    if active_order_id:
        order = await fnb_orders_collection.find_one({
            "_id": ObjectId(active_order_id),
            "sellerId": seller_id,
            "status": "pending_confirmation"
        })
        if order:
            if not force:
                raise HTTPException(
                    status_code=400,
                    detail="Bàn đang có đơn hàng chưa thanh toán. Vui lòng thanh toán đơn hàng trước khi giải phóng bàn, hoặc chọn 'Tự động hủy đơn' (forceCancelOrder: true)."
                )
            else:
                # Tự động hủy đơn hàng vì giải phóng bàn cưỡng chế
                await fnb_orders_collection.update_one(
                    {"_id": order["_id"]},
                    {"$set": {
                        "status": "cancelled",
                        "cancelled_at": now,
                        "cancel_reason": "Giải phóng bàn cưỡng chế từ nhân viên"
                    }}
                )

    # Giải phóng bàn này về bàn trống (status = 0)
    await fnb_tables_collection.update_one(
        {"_id": table["_id"]},
        {"$set": {
            "status": 0,
            "activeOrderId": None,
            "parentTableId": None,
            "updatedAt": now
        }}
    )

    # Nếu đây là bàn chính, giải phóng luôn các bàn phụ đang ghép vào nó
    await fnb_tables_collection.update_many(
        {"parentTableId": str(table["_id"]), "sellerId": seller_id},
        {"$set": {
            "status": 0,
            "activeOrderId": None,
            "parentTableId": None,
            "updatedAt": now
        }}
    )

    await invalidate_fnb_tables_cache(seller_id)
    try:
        await redis_client.delete(f"fnb_orders:{seller_id}")
    except:
        pass

    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({"type": "fnb_tables_updated"}))

    return {"status": "success", "message": f"Đã giải phóng bàn {table['name']} về trạng thái bàn trống"}
