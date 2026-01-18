import os
from dotenv import load_dotenv
import httpx
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

# Nạp các biến từ file .env vào môi trường hệ thống
load_dotenv() 
# Lấy giá trị ra bằng os.getenv
BANK_API_KEY = os.getenv("BANK_API_KEY")
BANK_API_SECRET = os.getenv("BANK_API_SECRET")
BASE_URL = "https://api.banklookup.net"

router = APIRouter()

class BankVerifyRequest(BaseModel):
    bank_code: str
    account_number: str


@router.post("/verify-bank")
async def verify_bank_account(req: BankVerifyRequest):
    req.bank_code == 'MOMO',
    # Kiểm tra xem key đã được nạp thành công chưa
    if not BANK_API_KEY or not BANK_API_SECRET:
        raise HTTPException(status_code=500, detail="Thiếu cấu hình API Key trong server")

    headers = {
        "x-api-key": BANK_API_KEY,
        "x-api-secret": BANK_API_SECRET,
        "Content-Type": "application/json"
    }
    
    async with httpx.AsyncClient() as client:
        try:
            # Gọi API kiểm tra tài khoản
            bank_payload = {"bank": req.bank_code, "account": req.account_number}
            bank_res = await client.post(f"{BASE_URL}", headers=headers, json=bank_payload)
            bank_data = bank_res.json()

            return {
                "success": bank_data.get("success", False),
                "account_name": bank_data.get("data", {}).get("ownerName", "Không rõ"),
                "msg": bank_data.get("msg", "Thành công")
            }
        except Exception as e:
            raise HTTPException(status_code=500, detail=f"Lỗi kết nối API: {str(e)}")
        
# Lấy danh sách ngân hàng
@router.get("/banks")
async def get_bank_list():
    headers = {
        "x-api-key": BANK_API_KEY,
        "x-api-secret": BANK_API_SECRET,
    }
    async with httpx.AsyncClient() as client:
        try:
            # Gọi API lấy danh sách ngân hàng
            response = await client.get("https://api.banklookup.net/bank/list", headers=headers)
            
            if response.status_code == 200:
                data = response.json()
                # Trả về danh sách ngân hàng cho Flutter
                return data.get("data", [])
            else:
                raise HTTPException(status_code=response.status_code, detail="Không thể lấy danh sách ngân hàng")
        except Exception as e:
            raise HTTPException(status_code=500, detail=str(e))
        