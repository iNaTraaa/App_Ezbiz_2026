import random
import time
from typing import Dict
from fastapi import HTTPException, BackgroundTasks, APIRouter
from pydantic import BaseModel, EmailStr
from datetime import datetime, timedelta
import bcrypt

from fastapi_mail import FastMail, MessageSchema, MessageType

from app.core.database import redis_client, users_collection
from app.auth.otp import conf, otp_cooldowns

router = APIRouter()

# Bộ nhớ tạm lưu OTP quên mật khẩu (tách riêng với OTP đăng ký)
reset_otp_db: Dict[str, dict] = {}


async def send_reset_otp_email(email: str, otp: str):
    message = MessageSchema(
        subject="Mã OTP Đặt Lại Mật Khẩu",
        recipients=[email],
        body=f"Mã OTP đặt lại mật khẩu của bạn là: <b>{otp}</b>. Hiệu lực trong 5 phút.",
        subtype=MessageType.html
    )
    fm = FastMail(conf)
    await fm.send_message(message)


class ForgotEmailSchema(BaseModel):
    email: EmailStr


class ForgotVerifyOTPSchema(BaseModel):
    email: EmailStr
    otp: str


class ResetPasswordSchema(BaseModel):
    email: EmailStr
    newPassword: str


# Gửi OTP quên mật khẩu: email PHẢI tồn tại trong hệ thống
@router.post("/auth/forgot-password/send-otp")
async def request_reset_otp(data: ForgotEmailSchema, background_tasks: BackgroundTasks):
    email = data.email.strip().lower()

    existing_user = await users_collection.find_one({"email": email})
    if not existing_user:
        raise HTTPException(status_code=400, detail="Email này chưa được đăng ký tài khoản.")

    now = datetime.now()

    # Kiểm tra spam (dùng chung cooldown với OTP đăng ký)
    if email in otp_cooldowns:
        last_sent = otp_cooldowns[email]
        if now < last_sent + timedelta(seconds=60):
            seconds_left = int((last_sent + timedelta(seconds=60) - now).total_seconds())
            raise HTTPException(
                status_code=429,
                detail=f"Vui lòng đợi {seconds_left} giây nữa để gửi lại mã."
            )

    otp = str(random.randint(100000, 999999))
    reset_otp_db[email] = {
        "otp": otp,
        "expires": time.time() + 300  # Hết hạn sau 5 phút
    }

    otp_cooldowns[email] = now

    background_tasks.add_task(send_reset_otp_email, email, otp)

    return {"message": "OTP đặt lại mật khẩu đã được gửi!"}


# Xác nhận OTP quên mật khẩu
@router.post("/auth/forgot-password/verify-otp")
async def verify_reset_otp(data: ForgotVerifyOTPSchema):
    email = data.email.strip().lower()
    user_otp_data = reset_otp_db.get(email)

    if not user_otp_data or time.time() > user_otp_data["expires"]:
        raise HTTPException(status_code=400, detail="Mã OTP không tồn tại hoặc hết hạn.")

    if data.otp != user_otp_data["otp"]:
        raise HTTPException(status_code=400, detail="Mã OTP sai.")

    del reset_otp_db[email]

    # Lưu trạng thái được phép đặt lại mật khẩu vào Redis (hiệu lực 10 phút)
    try:
        await redis_client.set(f"reset_allowed:{email}", "1", ex=600)
    except Exception as e:
        print(f"Redis: Lỗi lưu trạng thái reset password: {e}")
        raise HTTPException(status_code=500, detail="Lỗi hệ thống, vui lòng thử lại.")

    return {"message": "Xác thực thành công! Bạn có thể đặt lại mật khẩu mới."}


# Đặt lại mật khẩu mới
@router.post("/auth/forgot-password/reset")
async def reset_password(data: ResetPasswordSchema):
    email = data.email.strip().lower()

    # Kiểm tra email đã vượt qua xác thực OTP chưa
    reset_allowed = await redis_client.get(f"reset_allowed:{email}")
    if not reset_allowed:
        raise HTTPException(
            status_code=400,
            detail="Vui lòng xác thực mã OTP trước khi đặt lại mật khẩu."
        )

    if len(data.newPassword) < 6:
        raise HTTPException(status_code=400, detail="Mật khẩu mới phải có ít nhất 6 ký tự.")

    user = await users_collection.find_one({"email": email})
    if not user:
        raise HTTPException(status_code=400, detail="Tài khoản không tồn tại.")

    # Mã hóa mật khẩu mới bằng bcrypt
    salt = bcrypt.gensalt()
    hashed_password = bcrypt.hashpw(data.newPassword.encode('utf-8'), salt).decode('utf-8')

    await users_collection.update_one(
        {"_id": user["_id"]},
        {"$set": {"password_hash": hashed_password}}
    )

    # Xóa trạng thái cho phép reset
    await redis_client.delete(f"reset_allowed:{email}")

    return {"message": "Đặt lại mật khẩu thành công!"}
