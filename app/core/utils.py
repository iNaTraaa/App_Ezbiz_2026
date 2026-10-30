from fastapi import Header, HTTPException, Depends
from bson import ObjectId
from typing import Optional, Dict, Any
import jwt
import os
from app.core.database import users_collection

SECRET_KEY = os.getenv("JWT_SECRET", "ezbiz_super_secret_key_123")

# Danh sách email mặc định luôn có quyền Super Admin
DEFAULT_SUPER_ADMIN_EMAILS = {
   "ezbiz@admin.com",
}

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
    Kiểm tra trạng thái tài khoản người dùng (isActive).
    """
    seller_id = None
    if authorization and authorization.lower().startswith("bearer "):
        try:
            token = authorization.split(" ", 1)[1].strip()
            payload = jwt.decode(token, SECRET_KEY, algorithms=["HS256"])
            seller_id = payload.get("sub")
        except Exception:
            pass
            
    if not seller_id and x_seller_id:
        seller_id = x_seller_id.strip()
        
    if not seller_id:
        raise HTTPException(status_code=401, detail="Thiếu thông tin xác thực")

    user = await users_collection.find_one(get_id_query(seller_id), {"isActive": 1})
    if not user:
        raise HTTPException(status_code=404, detail="Không tìm thấy thông tin tài khoản")

    if not user.get("isActive", True):
        raise HTTPException(
            status_code=403,
            detail="Tài khoản của bạn đã bị khóa. Vui lòng liên hệ quản trị viên."
        )

    return seller_id

async def get_current_user(
    authorization: Optional[str] = Header(None),
    x_seller_id: Optional[str] = Header(None, alias="X-Seller-ID")
) -> Dict[str, Any]:
    """
    Dependency lấy thông tin user hiện tại từ DB dựa trên Token hoặc X-Seller-ID.
    Kiểm tra trạng thái tài khoản (isActive).
    """
    seller_id = await get_seller_id(authorization=authorization, x_seller_id=x_seller_id)
    user = await users_collection.find_one(get_id_query(seller_id))
    if not user:
        raise HTTPException(status_code=404, detail="Không tìm thấy thông tin tài khoản")
        
    if not user.get("isActive", True):
        raise HTTPException(status_code=403, detail="Tài khoản của bạn đã bị khóa. Vui lòng liên hệ quản trị viên.")
        
    return user

async def require_super_admin(
    current_user: Dict[str, Any] = Depends(get_current_user)
) -> Dict[str, Any]:
    """
    Dependency yêu cầu quyền Super Admin.
    Nếu không phải super_admin, trả về 403 Forbidden.
    """
    role = current_user.get("role", "user")
    email = current_user.get("email", "").strip().lower()
    
    # Kiểm tra theo role hoặc nằm trong danh sách email Super Admin mặc định
    if role != "super_admin" and email not in DEFAULT_SUPER_ADMIN_EMAILS:
        raise HTTPException(
            status_code=403, 
            detail="Quyền truy cập bị từ chối. Yêu cầu quyền Super Admin."
        )
    return current_user
