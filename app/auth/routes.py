from fastapi import APIRouter, HTTPException, status
from .models import UserRegister, UserLogin
from ..database import database
from passlib.context import CryptContext
from datetime import datetime, timedelta
from jose import jwt
import firebase_admin
from firebase_admin import credentials, auth
from fastapi import FastAPI, HTTPException, Depends
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials

router = APIRouter()
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


# Cấu hình bảo mật 
SECRET_KEY = "123456" 
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 60



if not firebase_admin._apps:
    # Đảm bảo đường dẫn tới file JSON xác thực của bạn là chính xác
    cred = credentials.Certificate("ezbiz_admsdk.json")
    firebase_admin.initialize_app(cred)

app = FastAPI()
security = HTTPBearer()

def verify_firebase_token(res: HTTPAuthorizationCredentials = Depends(security)):
    try:
        # res.credentials lấy ra chuỗi token từ header "Authorization: Bearer <token>"
        # Xác thực ID Token gửi từ Flutter thông qua Firebase Admin SDK
        decoded_token = auth.verify_id_token(res.credentials)
        return decoded_token # Trả về dictionary chứa uid, email, name...
    except Exception: # Trong Python dùng 'except', không dùng 'catch'
        raise HTTPException(
            status_code=401, 
            detail="Token không hợp lệ hoặc đã hết hạn"
        )

@app.get("/users/me")
def get_user_info(user_data: dict = Depends(verify_firebase_token)):
    # user_data chứa thông tin lấy được từ Firebase Token sau khi verify thành công
    return {"message": "Thành công", "user": user_data}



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