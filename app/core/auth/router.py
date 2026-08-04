import os
from fastapi import APIRouter, HTTPException, Depends
from app.core.database import users_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from pydantic import BaseModel, EmailStr
from datetime import datetime, timedelta, timezone
from typing import Optional
import bcrypt
import jwt

router = APIRouter(prefix="/api/auth")

SECRET_KEY = os.getenv("JWT_SECRET", "ezbiz_super_secret_key_123")

class RegisterSchema(BaseModel):
    fullName: str
    email: EmailStr
    password: str
    mst: Optional[str] = ""

class LoginSchema(BaseModel):
    email: EmailStr
    password: str

class UserProfileResponse(BaseModel):
    id: str
    fullName: str
    email: str
    mst: str
    bank_name: Optional[str] = ""
    bank_no: Optional[str] = ""
    bank_owner: Optional[str] = ""

@router.get("/check-email")
async def check_email_exists(email: str):
    email_clean = email.strip().lower()
    user = await users_collection.find_one({"email": email_clean})
    return {"exists": user is not None}

@router.post("/register")
async def register(data: RegisterSchema):
    email_clean = data.email.strip().lower()
    
    # Kiểm tra xem email đã tồn tại trong MongoDB chưa
    existing_user = await users_collection.find_one({"email": email_clean})
    if existing_user:
        raise HTTPException(status_code=400, detail="Email này đã được đăng ký bởi người khác.")
        
    # Xác thực xem email đã vượt qua xác thực OTP chưa
    otp_verified = await redis_client.get(f"verified_email:{email_clean}")
    if not otp_verified:
        print(f"DEBUG REGISTER: Thất bại - Email '{email_clean}' chưa được xác thực OTP trong Redis.")
        raise HTTPException(
            status_code=400,
            detail="Vui lòng xác thực mã OTP gửi qua email trước khi tiến hành đăng ký tài khoản."
        )
        
    # Mã hóa mật khẩu bằng bcrypt
    salt = bcrypt.gensalt()
    hashed_password = bcrypt.hashpw(data.password.encode('utf-8'), salt).decode('utf-8')
    
    # Chuẩn bị dữ liệu tài khoản
    user_doc = {
        "fullName": data.fullName.strip(),
        "email": email_clean,
        "password_hash": hashed_password,
        "mst": data.mst.strip() if data.mst else "",
        "bank_name": "",
        "bank_no": "",
        "bank_owner": "",
        "createdAt": datetime.now(timezone.utc),
        "lastLogin": datetime.now(timezone.utc)
    }
    
    result = await users_collection.insert_one(user_doc)
    
    # Xóa trạng thái đã xác thực OTP trong Redis
    await redis_client.delete(f"verified_email:{email_clean}")
    
    return {
        "status": "success",
        "message": "Đăng ký thành công!",
        "user_id": str(result.inserted_id)
    }

@router.post("/login")
async def login(data: LoginSchema):
    email_clean = data.email.strip().lower()
    
    user = await users_collection.find_one({"email": email_clean})
    if not user:
        raise HTTPException(status_code=400, detail="Tài khoản không tồn tại. Vui lòng kiểm tra lại email.")
        
    # Kiểm tra mật khẩu
    password_hash = user.get("password_hash")
    if not password_hash or not bcrypt.checkpw(data.password.encode('utf-8'), password_hash.encode('utf-8')):
        raise HTTPException(status_code=400, detail="Mật khẩu không chính xác.")
        
    # Cập nhật thời gian đăng nhập cuối
    await users_collection.update_one(
        {"_id": user["_id"]},
        {"$set": {"lastLogin": datetime.now(timezone.utc)}}
    )
    
    # Tạo JWT Token
    token_payload = {
        "sub": str(user["_id"]),
        "email": user["email"],
        "exp": datetime.utcnow() + timedelta(days=30)
    }
    token = jwt.encode(token_payload, SECRET_KEY, algorithm="HS256")
    
    return {
        "status": "success",
        "token": token,
        "user": {
            "id": str(user["_id"]),
            "email": user["email"],
            "fullName": user.get("fullName", "")
        }
    }

@router.get("/profile", response_model=UserProfileResponse)
async def get_profile(seller_id: str = Depends(get_seller_id)):
    user = await users_collection.find_one(get_id_query(seller_id))
    if not user:
        raise HTTPException(status_code=404, detail="Không tìm thấy thông tin tài khoản")
        
    return {
        "id": str(user["_id"]),
        "fullName": user.get("fullName", ""),
        "email": user.get("email", ""),
        "mst": user.get("mst", ""),
        "bank_name": user.get("bank_name", ""),
        "bank_no": user.get("bank_no", ""),
        "bank_owner": user.get("bank_owner", "")
    }
