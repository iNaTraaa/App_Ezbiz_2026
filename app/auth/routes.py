from fastapi import APIRouter, HTTPException, status
from .models import UserRegister, UserLogin
from ..database import database
from passlib.context import CryptContext
from datetime import datetime, timedelta
from jose import jwt


router = APIRouter()
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


# Cấu hình bảo mật 
SECRET_KEY = "123456" 
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 60

def create_access_token(data: dict):
    to_encode = data.copy()
    expire = datetime.utcnow() + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode.update({"exp": expire})
    encoded_jwt = jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)
    return encoded_jwt

@router.post("/register")
async def register(user: UserRegister):
    # Kiểm tra email tồn tại chưa
    existing_user = await database["users"].find_one({"email": user.email})
    if existing_user:
        raise HTTPException(status_code=400, detail="Email đã được đăng ký")
    # Mã hóa mật khẩu
    hashed_password = pwd_context.hash(user.password)
    # Lưu vào MongoDB
    new_user = user.dict()
    new_user["password"] = hashed_password
    await database["users"].insert_one(new_user)
    return {"message": "Đăng ký thành công!"}

@router.post("/login")
async def login(user: UserLogin):
    # Làm sạch email và mật khẩu đầu vào
    email_clean = user.email.strip().lower()
    password_clean = user.password.strip()
     # Tìm user
    db_user = await database["users"].find_one({"email": email_clean})
    if not db_user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, 
            detail="Email hoặc mật khẩu không đúng"
        )
    # Dùng pwd_context.verify để so sánh mật khẩu hash
    is_password_correct = pwd_context.verify(password_clean, db_user["password"])

    if not is_password_correct:
        print("=> Kết quả: Mật khẩu không khớp!")
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, 
            detail="Email hoặc mật khẩu không đúng"
        )
    # Tạo token
    access_token = create_access_token(data={"sub": db_user["email"]})
    print(f"=> Đăng nhập thành công cho: {db_user.get('fullName')}")

    return {
        "message": "Đăng nhập thành công",
        "access_token": access_token,
        "token_type": "bearer",
        "user": db_user.get("fullName", "Người dùng") 
    }