import json
from datetime import datetime, timezone
from fastapi import APIRouter, HTTPException, Depends
from pydantic import BaseModel
from typing import List, Optional
from bson import ObjectId

from app.core.database import fnb_categories_collection, food_items_collection, redis_client
from app.core.utils import get_seller_id

router = APIRouter(prefix="/api/fnb/categories")

class FnbCategorySchema(BaseModel):
    name: str

async def clean_fnb_categories_cache(seller_id: str):
    try:
        await redis_client.delete(f"fnb_categories:{seller_id}")
        await redis_client.delete(f"fnb_categories_counts:{seller_id}")
        await redis_client.delete(f"fnb_food_items_categories:{seller_id}")
        await redis_client.delete(f"fnb_food_items_by_category:{seller_id}")
        print(f"Redis: Đã xóa cache danh mục F&B cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi xóa cache danh mục F&B: {e}")

# Endpoint lấy danh sách các danh mục F&B
@router.get("")
async def get_fnb_categories(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_categories:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy danh sách danh mục F&B từ cache cho Shop {seller_id}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache fnb_categories: {e}")

    cursor = fnb_categories_collection.find({"sellerId": seller_id})
    results = await cursor.to_list(length=1000)
    categories = []
    for doc in results:
        categories.append({
            "id": str(doc["_id"]),
            "name": doc["name"]
        })

    try:
        await redis_client.set(cache_key, json.dumps(categories), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache fnb_categories: {e}")
    return categories

# Endpoint thêm danh mục F&B mới
@router.post("")
async def create_fnb_category(category: FnbCategorySchema, seller_id: str = Depends(get_seller_id)):
    name_clean = category.name.strip()
    if not name_clean:
        raise HTTPException(status_code=400, detail="Tên danh mục không được để trống")

    # Kiểm tra danh mục trùng
    exist = await fnb_categories_collection.find_one({"name": name_clean, "sellerId": seller_id})
    if exist:
        raise HTTPException(status_code=400, detail="Danh mục này đã tồn tại")

    doc = {
        "name": name_clean,
        "sellerId": seller_id,
        "createdAt": datetime.now(timezone.utc)
    }
    result = await fnb_categories_collection.insert_one(doc)
    doc_id = str(result.inserted_id)

    await clean_fnb_categories_cache(seller_id)
    return {"id": doc_id, "name": name_clean}

# Endpoint cập nhật danh mục F&B
@router.put("/{category_id}")
async def update_fnb_category(category_id: str, category: FnbCategorySchema, seller_id: str = Depends(get_seller_id)):
    name_clean = category.name.strip()
    if not name_clean:
        raise HTTPException(status_code=400, detail="Tên danh mục không được để trống")

    result = await fnb_categories_collection.update_one(
        {"_id": ObjectId(category_id) if ObjectId.is_valid(category_id) else category_id, "sellerId": seller_id},
        {"$set": {"name": name_clean}}
    )
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy danh mục để cập nhật")

    await clean_fnb_categories_cache(seller_id)
    return {"status": "success"}

# Endpoint xóa danh mục F&B
@router.delete("/{category_id}")
async def delete_fnb_category(category_id: str, seller_id: str = Depends(get_seller_id)):
    result = await fnb_categories_collection.delete_one(
        {"_id": ObjectId(category_id) if ObjectId.is_valid(category_id) else category_id, "sellerId": seller_id}
    )
    if result.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy danh mục để xóa")

    await clean_fnb_categories_cache(seller_id)
    return {"status": "success"}

# Endpoint lấy số lượng món ăn trong các danh mục F&B
@router.get("/counts")
async def get_fnb_category_counts(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_categories_counts:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy thống kê số lượng danh mục F&B từ cache cho Shop {seller_id}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache fnb_category_counts: {e}")

    pipeline = [
        {"$match": {"sellerId": seller_id}},
        {"$group": {"_id": "$category", "count": {"$sum": 1}}}
    ]
    cursor = food_items_collection.aggregate(pipeline)
    results = await cursor.to_list(length=1000)
    counts = {}
    for doc in results:
        cat_name = doc["_id"] if doc["_id"] else ""
        counts[cat_name] = doc["count"]

    try:
        await redis_client.set(cache_key, json.dumps(counts), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache fnb_category_counts: {e}")
    return counts

# Endpoint lấy chi tiết 1 danh mục F&B
@router.get("/{category_id}")
async def get_fnb_category(category_id: str, seller_id: str = Depends(get_seller_id)):
    doc = await fnb_categories_collection.find_one(
        {"_id": ObjectId(category_id) if ObjectId.is_valid(category_id) else category_id, "sellerId": seller_id}
    )
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy danh mục")
    doc["id"] = str(doc["_id"])
    return {"id": doc["id"], "name": doc["name"]}
