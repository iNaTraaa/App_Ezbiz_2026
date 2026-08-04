import os
import uuid
import shutil
from fastapi import APIRouter, HTTPException, UploadFile, File

router = APIRouter(prefix="/api/uploads")

# Thư mục lưu trữ file ảnh tĩnh
UPLOAD_DIR = os.path.join("app", "static", "uploads")
os.makedirs(UPLOAD_DIR, exist_ok=True)

@router.post("")
async def upload_image(file: UploadFile = File(...)):
    try:
        # Tạo tên file ngẫu nhiên tránh trùng lặp
        file_ext = os.path.splitext(file.filename)[1]
        unique_filename = f"{uuid.uuid4().hex}{file_ext}"
        file_path = os.path.join(UPLOAD_DIR, unique_filename)
        
        # Ghi file vật lý lên server
        with open(file_path, "wb") as buffer:
            shutil.copyfileobj(file.file, buffer)
            
        # Trả về URL tương đối để truy cập file tĩnh
        relative_url = f"/static/uploads/{unique_filename}"
        return {"imageUrl": relative_url}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Lỗi tải file lên: {str(e)}")
