from fastapi import Header, HTTPException
from bson import ObjectId
from typing import Optional
import jwt
import os

SECRET_KEY = os.getenv("JWT_SECRET", "ezbiz_super_secret_key_123")

def get_id_query(doc_id: str):
    """
    Helper để sinh query tìm kiếm theo _id, hỗ trợ cả string ID và ObjectId.
    """
    try:
        return {"_id": ObjectId(doc_id)}
    except Exception:
        return {"_id": doc_id}

async def get_seller_id(
    authorization: Optional[str] = Header(None),
    x_seller_id: Optional[str] = Header(None, alias="X-Seller-ID")
):
    """
    Dependency lấy seller_id từ JWT token hoặc X-Seller-ID header.
    Hỗ trợ chuyển đổi mượt mà không gây breaking changes.
    """
    if authorization and authorization.lower().startswith("bearer "):
        try:
            token = authorization.split(" ", 1)[1].strip()
            payload = jwt.decode(token, SECRET_KEY, algorithms=["HS256"])
            seller_id = payload.get("sub")
            if seller_id:
                return seller_id
        except Exception:
            pass
            
    if x_seller_id:
        return x_seller_id.strip()
        
    raise HTTPException(status_code=401, detail="Thiếu thông tin xác thực (JWT Token hoặc X-Seller-ID)")
