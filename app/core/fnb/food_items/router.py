import json
import re
from fastapi import APIRouter, HTTPException, Depends
from typing import List, Optional
from pydantic import BaseModel, Field
from datetime import datetime, timezone
from bson import ObjectId

from app.core.database import food_items_collection, redis_client
from app.core.utils import get_seller_id, get_id_query

router = APIRouter(prefix="/api/fnb/food-items")


async def invalidate_fnb_food_items_cache(seller_id: str):
    """
    Xoá cache danh sách món ăn (F&B) của shop.
    """
    try:
        pattern = f"fnb_food_items:{seller_id}:*"
        keys = await redis_client.keys(pattern)
        if keys:
            await redis_client.delete(*keys)
            print(f"Redis: Đã xoá {len(keys)} key cache food_items của Shop {seller_id}")
        await redis_client.delete(f"fnb_food_items_categories:{seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi khi xoá cache food_items: {e}")


class FoodItemBase(BaseModel):
    name: str
    price: float
    category: str
    description: Optional[str] = ""
    imageUrl: Optional[str] = None
    isAvailable: bool = True


class FoodItemCreate(FoodItemBase):
    pass


class FoodItemUpdate(BaseModel):
    name: Optional[str] = None
    price: Optional[float] = None
    category: Optional[str] = None
    description: Optional[str] = None
    imageUrl: Optional[str] = None
    isAvailable: Optional[bool] = None


class FoodItemResponse(FoodItemBase):
    id: str
    sellerId: str
    createdAt: Optional[datetime] = None
    updatedAt: Optional[datetime] = None


class AvailabilityPatch(BaseModel):
    isAvailable: bool


def _serialize(doc: dict) -> dict:
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    return doc


@router.get("", response_model=List[FoodItemResponse])
async def list_food_items(
    category: Optional[str] = None,
    q: Optional[str] = None,
    seller_id: str = Depends(get_seller_id)
):
    cat_str = category if category else "all"
    q_str = q.strip() if q else ""
    cache_key = f"fnb_food_items:{seller_id}:{cat_str}:{q_str}"

    try:
        cached = await redis_client.get(cache_key)
        if cached:
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache food_items: {e}")

    query: dict = {"sellerId": seller_id}
    if category and category != "Phân loại":
        query["category"] = category
    if q_str:
        # Tìm theo tên, không phân biệt hoa thường
        query["name"] = {"$regex": re.escape(q_str), "$options": "i"}

    cursor = food_items_collection.find(query)
    results = await cursor.to_list(length=1000)
    items = [_serialize(doc) for doc in results]

    try:
        await redis_client.set(cache_key, json.dumps(items, default=str), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache food_items: {e}")

    return items


@router.get("/categories", response_model=List[str])
async def list_food_item_categories(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_food_items_categories:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache categories: {e}")

    cursor = food_items_collection.find({"sellerId": seller_id})
    results = await cursor.to_list(length=1000)
    cats = {doc.get("category", "") for doc in results if doc.get("category")}

    out = sorted(list(cats))
    try:
        await redis_client.set(cache_key, json.dumps(out), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache categories: {e}")
    return out


@router.get("/{item_id}", response_model=FoodItemResponse)
async def get_food_item(item_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(item_id)
    query["sellerId"] = seller_id
    doc = await food_items_collection.find_one(query)
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy món ăn")
    return _serialize(doc)


@router.post("", response_model=FoodItemResponse)
async def create_food_item(data: FoodItemCreate, seller_id: str = Depends(get_seller_id)):
    now = datetime.now(timezone.utc)
    doc = data.dict()
    doc["sellerId"] = seller_id
    doc["createdAt"] = now
    doc["updatedAt"] = now

    result = await food_items_collection.insert_one(doc)
    doc["_id"] = result.inserted_id
    await invalidate_fnb_food_items_cache(seller_id)
    return _serialize(doc)


@router.put("/{item_id}", response_model=FoodItemResponse)
async def update_food_item(
    item_id: str,
    data: FoodItemUpdate,
    seller_id: str = Depends(get_seller_id)
):
    query = get_id_query(item_id)
    query["sellerId"] = seller_id

    update_data = {k: v for k, v in data.dict(exclude_unset=True).items() if v is not None}
    if not update_data:
        raise HTTPException(status_code=400, detail="Không có trường nào để cập nhật")
    update_data["updatedAt"] = datetime.now(timezone.utc)

    result = await food_items_collection.update_one(query, {"$set": update_data})
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy món ăn để cập nhật")

    await invalidate_fnb_food_items_cache(seller_id)
    doc = await food_items_collection.find_one(query)
    return _serialize(doc)


@router.patch("/{item_id}/availability", response_model=FoodItemResponse)
async def toggle_availability(
    item_id: str,
    data: AvailabilityPatch,
    seller_id: str = Depends(get_seller_id)
):
    query = get_id_query(item_id)
    query["sellerId"] = seller_id
    result = await food_items_collection.update_one(
        query,
        {"$set": {"isAvailable": data.isAvailable, "updatedAt": datetime.now(timezone.utc)}}
    )
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy món ăn")

    await invalidate_fnb_food_items_cache(seller_id)
    doc = await food_items_collection.find_one(query)
    return _serialize(doc)


@router.delete("/{item_id}")
async def delete_food_item(item_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(item_id)
    query["sellerId"] = seller_id
    result = await food_items_collection.delete_one(query)
    if result.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy món ăn để xoá")

    await invalidate_fnb_food_items_cache(seller_id)
    return {"status": "success", "message": "Đã xoá món ăn"}
