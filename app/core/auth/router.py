import os
import httpx
from fastapi import APIRouter, HTTPException, Depends
from app.core.database import users_collection, redis_client
from app.core.utils import get_seller_id, get_id_query
from pydantic import BaseModel, EmailStr
from datetime import datetime, timedelta, timezone
from typing import Optional, Literal
import bcrypt
import jwt

router = APIRouter(prefix="/api/auth")

SECRET_KEY = os.getenv("JWT_SECRET", "ezbiz_super_secret_key_123")

BusinessType = Literal["grocery", "fnb"]
VALID_BUSINESS_TYPES = ("grocery", "fnb")

class RegisterSchema(BaseModel):
    fullName: str
    email: EmailStr
    password: str
    mst: Optional[str] = ""
    activeBusinessType: Optional[BusinessType] = "grocery"

class LoginSchema(BaseModel):
    email: EmailStr
    password: str

class ChangePasswordSchema(BaseModel):
    oldPassword: str
    newPassword: str

class BusinessTypeUpdateSchema(BaseModel):
    activeBusinessType: BusinessType

class UserProfileResponse(BaseModel):
    id: str
    fullName: str
    email: str
    mst: str
    bank_name: Optional[str] = ""
    bank_no: Optional[str] = ""
    bank_owner: Optional[str] = ""
    momo_no: Optional[str] = ""
    momo_owner: Optional[str] = ""
    activeBusinessType: str = "grocery"
    role: Optional[str] = "user"
    isActive: Optional[bool] = True
    subscription: Optional[dict] = {
        "planType": "trial",
        "status": "active"
    }

class UserProfileUpdateSchema(BaseModel):
    fullName: Optional[str] = None
    mst: Optional[str] = None
    bank_name: Optional[str] = None
    bank_no: Optional[str] = None
    bank_owner: Optional[str] = None
    momo_no: Optional[str] = None
    momo_owner: Optional[str] = None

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
    now_utc = datetime.now(timezone.utc)
    user_doc = {
        "fullName": data.fullName.strip(),
        "email": email_clean,
        "password_hash": hashed_password,
        "mst": data.mst.strip() if data.mst else "",
        "bank_name": "",
        "bank_no": "",
        "bank_owner": "",
        "activeBusinessType": data.activeBusinessType or "grocery",
        "role": "user",
        "isActive": True,
        "subscription": {
            "planType": "trial",
            "status": "active",
            "startDate": now_utc,
            "expiresAt": now_utc + timedelta(days=14),
            "autoRenew": False
        },
        "createdAt": now_utc,
        "lastLogin": now_utc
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
        
    # Kiểm tra trạng thái tài khoản
    if not user.get("isActive", True):
        raise HTTPException(status_code=403, detail="Tài khoản của bạn đã bị khóa. Vui lòng liên hệ quản trị viên.")

    # Cập nhật thời gian đăng nhập cuối
    await users_collection.update_one(
        {"_id": user["_id"]},
        {"$set": {"lastLogin": datetime.now(timezone.utc)}}
    )
    
    # Tạo JWT Token
    token_payload = {
        "sub": str(user["_id"]),
        "email": user["email"],
        "role": user.get("role", "user"),
        "exp": datetime.utcnow() + timedelta(days=30)
    }
    token = jwt.encode(token_payload, SECRET_KEY, algorithm="HS256")
    
    return {
        "status": "success",
        "token": token,
        "user": {
            "id": str(user["_id"]),
            "email": user["email"],
            "fullName": user.get("fullName", ""),
            "activeBusinessType": user.get("activeBusinessType", "grocery"),
            "role": user.get("role", "user"),
            "isActive": user.get("isActive", True),
            "subscription": user.get("subscription") or {
                "planType": "trial",
                "status": "active"
            }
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
        "bank_owner": user.get("bank_owner", ""),
        "momo_no": user.get("momo_no", ""),
        "momo_owner": user.get("momo_owner", ""),
        "activeBusinessType": user.get("activeBusinessType", "grocery"),
        "role": user.get("role", "user"),
        "isActive": user.get("isActive", True),
        "subscription": user.get("subscription") or {
            "planType": "trial",
            "status": "active"
        }
    }

@router.put("/profile")
async def update_profile(data: UserProfileUpdateSchema, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(seller_id)
    update_data = {k: v for k, v in data.dict(exclude_unset=True).items() if v is not None}
    if not update_data:
        return {"status": "success", "message": "Không có trường nào thay đổi"}
        
    result = await users_collection.update_one(query, {"$set": update_data})
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")
        
    return {"status": "success", "message": "Cập nhật hồ sơ thành công"}

class GoogleLoginSchema(BaseModel):
    idToken: str

@router.post("/google")
async def google_login(data: GoogleLoginSchema):
    token = data.idToken
    
    # Xác thực token với API công khai của Google
    async with httpx.AsyncClient() as client:
        response = await client.get(f"https://oauth2.googleapis.com/tokeninfo?id_token={token}")
        
    if response.status_code != 200:
        raise HTTPException(status_code=400, detail="Mã Google ID Token không hợp lệ hoặc đã hết hạn.")
        
    google_user = response.json()
    email = google_user.get("email")
    fullName = google_user.get("name", "")
    
    if not email:
        raise HTTPException(status_code=400, detail="Không thể lấy thông tin email từ Google Token.")
        
    email_clean = email.strip().lower()
    
    user = await users_collection.find_one({"email": email_clean})
    
    if not user:
        # Tự động đăng ký nếu chưa tồn tại
        now_utc = datetime.now(timezone.utc)
        user_doc = {
            "fullName": fullName,
            "email": email_clean,
            "mst": "",
            "bank_name": "",
            "bank_no": "",
            "bank_owner": "",
            "activeBusinessType": "grocery",
            "role": "user",
            "isActive": True,
            "subscription": {
                "planType": "trial",
                "status": "active",
                "startDate": now_utc,
                "expiresAt": now_utc + timedelta(days=14),
                "autoRenew": False
            },
            "createdAt": now_utc,
            "lastLogin": now_utc,
            "google_id": google_user.get("sub")
        }
        result = await users_collection.insert_one(user_doc)
        user_id = str(result.inserted_id)
        user_role = "user"
        user_is_active = True
        user_subscription = user_doc["subscription"]
    else:
        if not user.get("isActive", True):
            raise HTTPException(status_code=403, detail="Tài khoản của bạn đã bị khóa. Vui lòng liên hệ quản trị viên.")
            
        user_id = str(user["_id"])
        user_role = user.get("role", "user")
        user_is_active = user.get("isActive", True)
        user_subscription = user.get("subscription") or {
            "planType": "trial",
            "status": "active"
        }
        await users_collection.update_one(
            {"_id": user["_id"]},
            {"$set": {
                "lastLogin": datetime.now(timezone.utc),
                "google_id": google_user.get("sub")
            }}
        )
        
    # Tạo local JWT Token
    token_payload = {
        "sub": user_id,
        "email": email_clean,
        "role": user_role,
        "exp": datetime.utcnow() + timedelta(days=30)
    }
    jwt_token = jwt.encode(token_payload, SECRET_KEY, algorithm="HS256")
    
    return {
        "status": "success",
        "token": jwt_token,
        "user": {
            "id": user_id,
            "email": email_clean,
            "fullName": user.get("fullName", fullName) if user else fullName,
            "activeBusinessType": (user.get("activeBusinessType", "grocery") if user else "grocery"),
            "role": user_role,
            "isActive": user_is_active,
            "subscription": user_subscription
        }
    }

# Endpoint chuyển đổi mô hình kinh doanh (grocery <-> fnb)
@router.put("/business-type")
async def switch_business_type(
    data: BusinessTypeUpdateSchema,
    seller_id: str = Depends(get_seller_id)
):
    if data.activeBusinessType not in VALID_BUSINESS_TYPES:
        raise HTTPException(status_code=400, detail="Mô hình kinh doanh không hợp lệ.")

    query = get_id_query(seller_id)
    result = await users_collection.update_one(
        query,
        {"$set": {"activeBusinessType": data.activeBusinessType}}
    )
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")

    return {
        "status": "success",
        "message": f"Đã chuyển sang mô hình {data.activeBusinessType}.",
        "activeBusinessType": data.activeBusinessType
    }

# Endpoint đổi mật khẩu
@router.post("/change-password")
async def change_password(data: ChangePasswordSchema, seller_id: str = Depends(get_seller_id)):
    user = await users_collection.find_one(get_id_query(seller_id))
    if not user:
        raise HTTPException(status_code=404, detail="Không tìm thấy thông tin tài khoản")
        
    password_hash = user.get("password_hash")
    if not password_hash:
        raise HTTPException(
            status_code=400,
            detail="Tài khoản đăng nhập bằng Google không thể thay đổi mật khẩu."
        )
        
    if not bcrypt.checkpw(data.oldPassword.encode('utf-8'), password_hash.encode('utf-8')):
        raise HTTPException(status_code=400, detail="Mật khẩu cũ không chính xác.")
        
    salt = bcrypt.gensalt()
    new_hash = bcrypt.hashpw(data.newPassword.encode('utf-8'), salt).decode('utf-8')
    
    await users_collection.update_one(
        {"_id": user["_id"]},
        {"$set": {"password_hash": new_hash}}
    )
    
    return {"status": "success", "message": "Thay đổi mật khẩu thành công!"}
