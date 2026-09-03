import os
import random
import time
from typing import Dict
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException, BackgroundTasks, APIRouter
from pydantic import BaseModel, EmailStr
from fastapi_mail import ConnectionConfig, FastMail, MessageSchema, MessageType
from datetime import datetime, timedelta
from app.core.database import redis_client, users_collection

router = APIRouter()
#  Load file .env ngay khi khởi động
load_dotenv()
print(f"OTP: Email đang dùng là {os.getenv('MAIL_USERNAME')}")
app = FastAPI()
otp_cooldowns = {}
# Cấu hình email từ file .env
conf = ConnectionConfig(
    MAIL_USERNAME=os.getenv("MAIL_USERNAME"),
    MAIL_PASSWORD=os.getenv("MAIL_PASSWORD"),
    MAIL_FROM=os.getenv("MAIL_FROM"),
    MAIL_PORT=int(os.getenv("MAIL_PORT", 587)),
    MAIL_SERVER=os.getenv("MAIL_SERVER", "smtp.gmail.com"),
    MAIL_STARTTLS=True,
    MAIL_SSL_TLS=False,
    USE_CREDENTIALS=True
)

# Bộ nhớ tạm lưu OTP
otp_db: Dict[str, dict] = {}

class EmailSchema(BaseModel):
    email: EmailStr

class VerifyOTPSchema(BaseModel):
    email: EmailStr
    otp: str

async def send_otp_email(email: str, otp: str):
    message = MessageSchema(
        subject="Mã OTP Xác Thực",
        recipients=[email],
        body=f"Mã OTP của bạn là: <b>{otp}</b>. Hiệu lực trong 5 phút.",
        subtype=MessageType.html
    )
    fm = FastMail(conf)
    await fm.send_message(message)
@router.post("/auth/send-otp")
async def request_otp(data: EmailSchema, background_tasks: BackgroundTasks):
    email = data.email.strip().lower()
    
    # Kiểm tra email tồn tại trong MongoDB trước khi gửi OTP (flow ĐĂNG KÝ)
    existing_user = await users_collection.find_one({"email": email})
    if existing_user:
        raise HTTPException(status_code=400, detail="Email này đã được đăng ký bởi người khác.")
        
    now = datetime.now()

    # Kiểm tra spam
    if email in otp_cooldowns:
        last_sent = otp_cooldowns[email]
        # Nếu thời gian hiện tại vẫn chưa quá 60s kể từ lần gửi cuối
        if now < last_sent + timedelta(seconds=60):
            seconds_left = int((last_sent + timedelta(seconds=60) - now).total_seconds())
            raise HTTPException(
                status_code=429, # Lỗi yêu cầu quá nhiều request
                detail=f"Vui lòng đợi {seconds_left} giây nữa để gửi lại mã."
            )

    # Logic tạo và lưu OTP
    otp = str(random.randint(100000, 999999))
    otp_db[email] = {
        "otp": otp,
        "expires": time.time() + 300  # Hết hạn sau 5 phút
    }

    # Cập nhật thời gian gửi để chặn spam
    otp_cooldowns[email] = now

    # Gửi mail
    background_tasks.add_task(send_otp_email, email, otp)

    return {"message": "OTP đã được gửi!"}


# Xác nhận OTP 
@router.post("/auth/verify-otp")
async def verify_otp(data: VerifyOTPSchema):
    user_otp_data = otp_db.get(data.email)
    
    if not user_otp_data or time.time() > user_otp_data["expires"]:
        raise HTTPException(status_code=400, detail="Mã OTP không tồn tại hoặc hết hạn.")
    
    if data.otp != user_otp_data["otp"]:
        raise HTTPException(status_code=400, detail="Mã OTP sai.")
    
    del otp_db[data.email]
    
    # Lưu trạng thái đã xác thực email vào Redis (hiệu lực trong 10 phút)
    try:
        await redis_client.set(f"verified_email:{data.email.strip().lower()}", "1", ex=600)
    except Exception as e:
        print(f"Redis: Lỗi lưu trạng thái OTP: {e}")
        
    return {"message": "Xác thực thành công!", "token": "abc-xyz-123"}