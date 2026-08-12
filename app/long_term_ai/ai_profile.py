import os
from fastapi import APIRouter, HTTPException, Header, status, Depends
from app.core.database import users_collection
from app.core.utils import get_seller_id, get_id_query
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
    # Kiểm tra bảo mật
    if not EZBIZ_AI_KEY or x_api_key != EZBIZ_AI_KEY:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, 
            detail="Cung cấp API Key không hợp lệ"
        )

    user_id = data.user_id.strip()
    new_profile_data = data.ai_profile

    if not user_id:
        raise HTTPException(status_code=400, detail="User ID không được để trống")

    print(f"Nhận dữ liệu trích xuất cho User: {user_id}")

    try:
        # Ghi trực tiếp vào MongoDB
        # Sử dụng upsert=True để tạo mới tài liệu nếu chưa tồn tại, hoạt động tương tự merge=True trong Firestore
        await users_collection.update_one(
            {"_id": user_id},
            {"$set": {
                "ai_profile": new_profile_data,
                "memory_updated_at": datetime.now()
            }},
            upsert=True
        )

        print(f"Đã lưu thông tin vào MongoDB cho user {user_id}")
        
        return {
            "status": "success",
            "message": "Backend đã nhận và lưu trữ thành công."
        }

    except Exception as e:
        print(f"Lỗi MongoDB: {str(e)}")
        raise HTTPException(status_code=500, detail="Lỗi khi ghi vào cơ sở dữ liệu")

@router.get("/ai-profile")
async def get_ai_profile(seller_id: str = Depends(get_seller_id)):
    user = await users_collection.find_one(get_id_query(seller_id))
    if not user:
        raise HTTPException(status_code=404, detail="Không tìm thấy thông tin tài khoản")
    return {"ai_profile": user.get("ai_profile", {})}