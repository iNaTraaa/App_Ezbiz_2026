import json
from fastapi import APIRouter, HTTPException, Depends
from app.core.database import suppliers_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from pydantic import BaseModel
from typing import List, Optional
from bson import ObjectId

router = APIRouter(prefix="/api/suppliers")

class SupplierSchema(BaseModel):
  id: Optional[str] = None
  name: str
  phone: Optional[str] = ""
  address: Optional[str] = ""
  email: Optional[str] = ""
  imageUrl: Optional[str] = None

async def clean_suppliers_cache(seller_id: str):
  try:
    await redis_client.delete(f"suppliers:{seller_id}")
    print(f"Redis: Đã xóa cache nhà cung cấp cho Shop {seller_id}")
  except Exception as e:
    print(f"Redis: Lỗi xóa cache nhà cung cấp: {e}")

# Endpoint lấy danh sách nhà cung cấp
@router.get("", response_model=List[SupplierSchema])
async def get_suppliers(seller_id: str = Depends(get_seller_id)):
  cache_key = f"suppliers:{seller_id}"
  try:
    cached = await redis_client.get(cache_key)
    if cached:
      print(f"Redis: Lấy danh sách nhà cung cấp từ cache cho Shop {seller_id}")
      return json.loads(cached)
  except Exception as e:
    print(f"Redis: Lỗi đọc cache suppliers: {e}")

  cursor = suppliers_collection.find({"sellerId": seller_id})
  results = await cursor.to_list(length=1000)
  suppliers = []
  for doc in results:
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    suppliers.append(doc)

  try:
    await redis_client.set(cache_key, json.dumps(suppliers), ex=3600)
  except Exception as e:
    print(f"Redis: Lỗi ghi cache suppliers: {e}")
  return suppliers

# Endpoint tạo nhà cung cấp
@router.post("", response_model=SupplierSchema)
async def create_supplier(supplier: SupplierSchema, seller_id: str = Depends(get_seller_id)):
  doc_data = supplier.dict()
  doc_data.pop("id", None)
  doc_data["sellerId"] = seller_id
  
  result = await suppliers_collection.insert_one(doc_data)
  doc_data["id"] = str(result.inserted_id)

  await clean_suppliers_cache(seller_id)
  return doc_data

# Endpoint cập nhật nhà cung cấp
@router.put("/{supplier_id}", response_model=SupplierSchema)
async def update_supplier(supplier_id: str, supplier: SupplierSchema, seller_id: str = Depends(get_seller_id)):
  doc_data = supplier.dict()
  doc_data.pop("id", None)
  doc_data["sellerId"] = seller_id
  
  result = await suppliers_collection.update_one(
    {"_id": ObjectId(supplier_id) if ObjectId.is_valid(supplier_id) else supplier_id, "sellerId": seller_id},
    {"$set": doc_data}
  )
  if result.matched_count == 0:
    raise HTTPException(status_code=404, detail="Không tìm thấy nhà cung cấp")
  
  doc_data["id"] = supplier_id
  await clean_suppliers_cache(seller_id)
  return doc_data

# Endpoint xóa nhà cung cấp
@router.delete("/{supplier_id}")
async def delete_supplier(supplier_id: str, seller_id: str = Depends(get_seller_id)):
  result = await suppliers_collection.delete_one(
    {"_id": ObjectId(supplier_id) if ObjectId.is_valid(supplier_id) else supplier_id, "sellerId": seller_id}
  )
  if result.deleted_count == 0:
    raise HTTPException(status_code=404, detail="Không tìm thấy nhà cung cấp để xóa")

  await clean_suppliers_cache(seller_id)
  return {"status": "success", "message": "Xóa nhà cung cấp thành công"}

# Endpoint lấy chi tiết nhà cung cấp
@router.get("/{supplier_id}", response_model=SupplierSchema)
async def get_supplier(supplier_id: str, seller_id: str = Depends(get_seller_id)):
  doc = await suppliers_collection.find_one(
    {"_id": ObjectId(supplier_id) if ObjectId.is_valid(supplier_id) else supplier_id, "sellerId": seller_id}
  )
  if not doc:
    raise HTTPException(status_code=404, detail="Không tìm thấy nhà cung cấp")
  doc["id"] = str(doc["_id"])
  return doc
