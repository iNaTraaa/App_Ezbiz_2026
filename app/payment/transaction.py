from fastapi import APIRouter, HTTPException, Request, Form
from app.payment.adminservice import db
from datetime import datetime
from app.payment.adminservice import db
from pydantic import BaseModel
import re
router = APIRouter()


class PaymentRequest(BaseModel):
    order_code: str
    seller_id: str
# 1. API sinh mã QR động dựa trên thông tin ngân hàng của người bán
@router.get("/generate-qr/{order_id}")
async def generate_qr(order_id: str):
    try:
        # Lấy thông tin đơn hàng từ Firestore
        order_doc = db.collection('orders').document(order_id).get()
        if not order_doc.exists:
            raise HTTPException(status_code=404, detail="Không tìm thấy đơn hàng")
        
        order_data = order_doc.to_dict()
        seller_id = order_data.get("sellerId") # Phải đảm bảo khi tạo đơn có lưu sellerId
        amount = order_data.get("totalAmount")
        order_code = order_data.get("orderCode")

        # Lấy thông tin ngân hàng từ UserModel của người bán
        # Khớp với các key trong UserModel.toJson() của bạn
        user_doc = db.collection('users').document(seller_id).get()
        if not user_doc.exists:
            raise HTTPException(status_code=404, detail="Người bán chưa cấu hình ngân hàng")
        
        user_data = user_doc.to_dict()
        
        # Trích xuất dữ liệu ngân hàng
        bank_name = user_data.get("bank_name") # Mã định danh như MB, VCB...
        bank_no = user_data.get("bank_no")
        bank_owner = user_data.get("bank_owner")

        # Tạo link VietQR động
        # VietQR sẽ tự động điền Số tiền và Nội dung (orderCode) khi khách quét
        qr_url = (
            f"https://img.vietqr.io/image/{bank_name}-{bank_no}-qr_only.png"
            f"?amount={amount}&addInfo={order_code}&accountName={bank_owner}"
        )

        return {
            "status": "success",
            "qr_url": qr_url,
            "order_code": order_code
        }

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    

# Xác nhận thanh toán đơn hàng
@router.post("/confirm-payment")
async def confirm_payment_from_app(data: PaymentRequest):
    # 1. Làm sạch dữ liệu đầu vào
    clean_code = data.order_code.strip().upper()
    clean_seller = data.seller_id.strip()

    print(f"--- Đang xử lý: {clean_code} từ Shop: {clean_seller} ---")

    # 2. Truy vấn Firestore (Bỏ filter status ở đây để tìm kiếm rộng hơn)
    orders_ref = db.collection('orders')
    query = orders_ref \
        .where('orderCode', '==', clean_code) \
        .where('sellerId', '==', clean_seller) \
        .limit(1) \
        .get()

    # 3. Kiểm tra nếu không tồn tại mã đơn này của Shop này
    if not query or len(query) == 0:
        print(f"Không tìm thấy đơn hàng: {clean_code} của Shop {clean_seller}")
        raise HTTPException(status_code=404, detail=f"Đơn hàng {clean_code} không tồn tại trên hệ thống của shop.")

    order_doc = query[0]
    current_data = order_doc.to_dict()
    current_status = current_data.get("status")

    # 4. Xử lý logic trạng thái (Idempotency)
    if current_status == "completed":
        print(f"ℹĐơn hàng {clean_code} đã được xác nhận thành công.")
        return {
            "status": "already_confirmed", 
            "message": f"Đơn hàng {clean_code} đã hoàn thành thanh toán.",
            "data": current_data
        }

    # 5. Cập nhật thành công nếu trạng thái hợp lệ
    try:
        order_doc.reference.update({
            "status": "completed",
            "confirmed_at": datetime.now(),
            "payment_method": "Auto-Verified"
        })
        print(f"Xác nhận thành công đơn hàng: {clean_code}")
        
        return {
            "status": "success", 
            "message": f"Đơn hàng {clean_code} đã được xác nhận thành công."
        }
    except Exception as e:
        print(f"Lỗi khi cập nhật Firestore: {str(e)}")
        raise HTTPException(status_code=500, detail="Lỗi hệ thống khi cập nhật đơn hàng")