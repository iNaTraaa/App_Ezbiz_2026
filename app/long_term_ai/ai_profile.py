import os
from fastapi import APIRouter, HTTPException, Header, status
from app.payment.adminservice import db
from pydantic import BaseModel
from datetime import datetime
from dotenv import load_dotenv

load_dotenv()
EZBIZ_AI_KEY = os.getenv("EZBIZ_AI_KEY")

router = APIRouter()

# Model này phải khớp chính xác với payload mà AI gửi sang
class AiProfileData(BaseModel):
    user_id: str
    ai_profile: dict

@router.post("/sync-profile")
async def sync_ai_profile(
    data: AiProfileData, 
    x_api_key: str = Header(None) 
):
    #  Kiểm tra bảo mật (Chỉ cho phép AI API gọi vào)
    if not EZBIZ_AI_KEY or x_api_key != EZBIZ_AI_KEY:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, 
            detail="Cung cấp API Key không hợp lệ"
        )

    user_id = data.user_id.strip()
    new_profile_data = data.ai_profile

    if not user_id:
        raise HTTPException(status_code=400, detail="User ID không được để trống")

    print(f" Nhận dữ liệu trích xuất cho User: {user_id}")

    try:
        # Ghi trực tiếp vào Firestore
        user_ref = db.collection('users').document(user_id)
        
        # Lưu vào field ai_profile, dùng merge=True để không mất các data khác của user
        user_ref.set({
            "ai_profile": new_profile_data,
            "memory_updated_at": datetime.now()
        }, merge=True)

        print(f"Đã lưu thông tin vào Firebase cho user {user_id}")
        
        return {
            "status": "success",
            "message": "Backend đã nhận và lưu trữ thành công."
        }

    except Exception as e:
        print(f"Lỗi Firestore: {str(e)}")
        raise HTTPException(status_code=500, detail="Lỗi khi ghi vào cơ sở dữ liệu")