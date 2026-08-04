import json
from fastapi import APIRouter, HTTPException, Depends
from app.core.database import categories_collection, products_collection, redis_client
from app.core.utils import get_seller_id
from pydantic import BaseModel
from typing import List, Optional
from bson import ObjectId

router = APIRouter(prefix="/api/categories")

class CategorySchema(BaseModel):
  name: str

async def clean_categories_cache(seller_id: str):
  try:
    await redis_client.delete(f"categories:{seller_id}")
    await redis_client.delete(f"categories_counts:{seller_id}")
    print(f"Redis: Đã xóa cache danh mục cho Shop {seller_id}")
  except Exception as e:
    print(f"Redis: Lỗi xóa cache danh mục: {e}")

# Endpoint lấy danh sách các danh mục
@router.get("")
async def get_categories(seller_id: str = Depends(get_seller_id)):
  cache_key = f"categories:{seller_id}"
  try:
    cached = await redis_client.get(cache_key)
    if cached:
      print(f"Redis: Lấy danh sách danh mục từ cache cho Shop {seller_id}")
      return json.loads(cached)
  except Exception as e:
    print(f"Redis: Lỗi đọc cache categories: {e}")

  cursor = categories_collection.find({"sellerId": seller_id})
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
    print(f"Redis: Lỗi ghi cache categories: {e}")
  return categories

# Endpoint thêm danh mục
@router.post("")
async def create_category(category: CategorySchema, seller_id: str = Depends(get_seller_id)):
  doc = {
    "name": category.name.strip(),
    "sellerId": seller_id
  }
  
  # Kiểm tra danh mục trùng
  exist = await categories_collection.find_one({"name": category.name.strip(), "sellerId": seller_id})
  if exist:
    raise HTTPException(status_code=400, detail="Danh mục này đã tồn tại")
    
  result = await categories_collection.insert_one(doc)
  doc_id = str(result.inserted_id)

  await clean_categories_cache(seller_id)
  return {"id": doc_id, "name": category.name.strip()}

# Endpoint cập nhật danh mục
@router.put("/{category_id}")
async def update_category(category_id: str, category: CategorySchema, seller_id: str = Depends(get_seller_id)):
  result = await categories_collection.update_one(
    {"_id": ObjectId(category_id) if ObjectId.is_valid(category_id) else category_id, "sellerId": seller_id},
    {"$set": {"name": category.name.strip()}}
  )
  if result.matched_count == 0:
    raise HTTPException(status_code=404, detail="Không tìm thấy danh mục để cập nhật")

  await clean_categories_cache(seller_id)
  return {"status": "success"}

# Endpoint xóa danh mục
@router.delete("/{category_id}")
async def delete_category(category_id: str, seller_id: str = Depends(get_seller_id)):
  result = await categories_collection.delete_one(
    {"_id": ObjectId(category_id) if ObjectId.is_valid(category_id) else category_id, "sellerId": seller_id}
  )
  if result.deleted_count == 0:
    raise HTTPException(status_code=404, detail="Không tìm thấy danh mục để xóa")

  await clean_categories_cache(seller_id)
  return {"status": "success"}

# Endpoint lấy số lượng danh mục
@router.get("/counts")
async def get_category_counts(seller_id: str = Depends(get_seller_id)):
  cache_key = f"categories_counts:{seller_id}"
  try:
    cached = await redis_client.get(cache_key)
    if cached:
      print(f"Redis: Lấy thống kê số lượng danh mục từ cache cho Shop {seller_id}")
      return json.loads(cached)
  except Exception as e:
    print(f"Redis: Lỗi đọc cache category counts: {e}")

  pipeline = [
    {"$match": {"sellerId": seller_id}},
    {"$group": {"_id": "$category", "count": {"$sum": 1}}}
  ]
  cursor = products_collection.aggregate(pipeline)
  results = await cursor.to_list(length=1000)
  counts = {}
  for doc in results:
    cat_name = doc["_id"] if doc["_id"] else ""
    counts[cat_name] = doc["count"]

  try:
    await redis_client.set(cache_key, json.dumps(counts), ex=3600)
  except Exception as e:
    print(f"Redis: Lỗi ghi cache category counts: {e}")
  return counts

# Endpoint lấy chi tiết danh mục
@router.get("/{category_id}")
async def get_category(category_id: str, seller_id: str = Depends(get_seller_id)):
  doc = await categories_collection.find_one(
    {"_id": ObjectId(category_id) if ObjectId.is_valid(category_id) else category_id, "sellerId": seller_id}
  )
  if not doc:
    raise HTTPException(status_code=404, detail="Không tìm thấy danh mục")
  doc["id"] = str(doc["_id"])
  return {"id": doc["id"], "name": doc["name"]}
