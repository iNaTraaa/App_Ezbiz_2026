import os
import random
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException, BackgroundTasks, APIRouter
from pydantic import BaseModel, EmailStr
from fastapi_mail import ConnectionConfig, FastMail, MessageSchema, MessageType
from app.core.database import redis_client, users_collection

router = APIRouter()
#  Load file .env ngay khi khởi động
load_dotenv()
print(f"OTP: Email đang dùng là {os.getenv('MAIL_USERNAME')}")
app = FastAPI()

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
        
    # Kiểm tra spam dùng Redis
    was_set = await redis_client.set(f"otp_cooldown:{email}", "1", ex=60, nx=True)
    if not was_set:
        ttl = await redis_client.ttl(f"otp_cooldown:{email}")
        if ttl is None or ttl < 0:
            ttl = 60
        raise HTTPException(
            status_code=429,
            detail=f"Vui lòng đợi {ttl} giây nữa để gửi lại mã."
        )

    # Logic tạo và lưu OTP vào Redis (hiệu lực 5 phút)
    otp = str(random.randint(100000, 999999))
    await redis_client.set(f"otp:{email}", otp, ex=300)
   # print(f"Redis: Đã lưu OTP xác thực cho email {email} (TTL: 300s)")

    # Gửi mail qua ARQ Queue
    from app.queue.enqueue import enqueue_job
    await enqueue_job("send_otp_email_job", email, otp)

    return {"message": "OTP đã được gửi!"}


# Xác nhận OTP 
@router.post("/auth/verify-otp")
async def verify_otp(data: VerifyOTPSchema):
    email = data.email.strip().lower()
    stored_otp = await redis_client.get(f"otp:{email}")

    if not stored_otp:
        raise HTTPException(status_code=400, detail="Mã OTP không tồn tại hoặc hết hạn.")
    
    if data.otp != stored_otp:
        raise HTTPException(status_code=400, detail="Mã OTP sai.")
    
    await redis_client.delete(f"otp:{email}")
    # print(f"Redis: Đã xóa OTP xác thực sau khi verify thành công cho email {email}")
    
    # Lưu trạng thái đã xác thực email vào Redis (hiệu lực trong 10 phút)
    try:
        await redis_client.set(f"verified_email:{email}", "1", ex=600)
        # print(f"Redis: Đã lưu trạng thái verified_email cho email {email} (TTL: 600s)")
    except Exception as e:
        print(f"Redis: Lỗi lưu trạng thái OTP: {e}")
        
    return {"message": "Xác thực thành công!", "token": "abc-xyz-123"}