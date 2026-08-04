from fastapi import APIRouter, HTTPException, Depends
from app.core.database import suppliers_collection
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

@router.get("", response_model=List[SupplierSchema])
async def get_suppliers(seller_id: str = Depends(get_seller_id)):
    cursor = suppliers_collection.find({"sellerId": seller_id})
    results = await cursor.to_list(length=1000)
    suppliers = []
    for doc in results:
        doc["id"] = str(doc["_id"])
        suppliers.append(doc)
    return suppliers

@router.post("", response_model=SupplierSchema)
async def create_supplier(supplier: SupplierSchema, seller_id: str = Depends(get_seller_id)):
    doc_data = supplier.dict()
    doc_data.pop("id", None)
    doc_data["sellerId"] = seller_id
    
    result = await suppliers_collection.insert_one(doc_data)
    doc_data["id"] = str(result.inserted_id)
    return doc_data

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
    return doc_data

@router.delete("/{supplier_id}")
async def delete_supplier(supplier_id: str, seller_id: str = Depends(get_seller_id)):
    result = await suppliers_collection.delete_one(
        {"_id": ObjectId(supplier_id) if ObjectId.is_valid(supplier_id) else supplier_id, "sellerId": seller_id}
    )
    if result.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy nhà cung cấp để xóa")
    return {"status": "success", "message": "Xóa nhà cung cấp thành công"}
