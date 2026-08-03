from fastapi import APIRouter, HTTPException, Request, Form, Header, Depends, BackgroundTasks
from fastapi.security import APIKeyHeader
from app.payment.adminservice import db
from datetime import datetime
from pydantic import BaseModel, Field
import re
import os
import secrets
from app.analysis.sync_shop_performance import sync_shop_overall_performance

router = APIRouter()

# Khai báo bảo mật APIKeyHeader để Swagger hiển thị
api_key_header = APIKeyHeader(name="Authorization", auto_error=False)


class PaymentRequest(BaseModel):
    order_code: str
    seller_id: str


# Model mẫu 
class SePayWebhookPayload(BaseModel):
    id: int = Field(92704, description="ID giao dịch của SePay (dùng làm khóa chống trùng)")
    gateway: str = Field("Vietcombank", description="Tên ngân hàng của giao dịch")
    transactionDate: str = Field("2024-07-02 11:08:33", description="Định dạng YYYY-MM-DD HH:mm:ss")
    accountNumber: str = Field("1017588888", description="Số tài khoản ngân hàng nhận tiền")
    subAccount: str | None = Field("", description="Tài khoản phụ (nếu có)")
    code: str | None = Field("EZ1234", description="Mã thanh toán trích xuất từ nội dung chuyển khoản")
    content: str = Field("EZ1234 chuyen tien", description="Nội dung chuyển khoản gốc")
    transferType: str = Field("in", description="in (tiền vào) hoặc out (tiền ra)")
    description: str | None = Field("NGUYEN VAN A chuyen tien", description="Mô tả đầy đủ từ ngân hàng")
    transferAmount: int = Field(5000000, description="Số tiền giao dịch (đơn vị VNĐ)")
    accumulated: int | None = Field(105000000, description="Số dư sau giao dịch")
    referenceCode: str | None = Field("FT24012345678", description="Mã tham chiếu từ ngân hàng")


# API nhận Webhook từ SePay
@router.post("/payment/webhook")
async def sepay_webhook(
    payload: SePayWebhookPayload, 
    request: Request,
    background_tasks: BackgroundTasks,
    authorization: str = Depends(api_key_header)
):
    print(f"Webhook SePay - ID Giao dịch: {payload.id}")
    
   
    
    # Xác thực bằng Token
    webhook_token = os.getenv("WEBHOOK_SEPAY")
    if not webhook_token:
        print("Chưa cấu hình API key")
        raise HTTPException(status_code=500, detail="Chưa cấu hình API Key")

    if not authorization:
        for key, value in request.headers.items():
            print(f"  {key}: {value}")
        raise HTTPException(status_code=401, detail="Token không hợp lệ")

    # Trích xuất token  
    authorization_clean = authorization.strip()
    if authorization_clean.lower().startswith("apikey "):
        token = authorization_clean.split(" ", 1)[1].strip()
    else:
        token = authorization_clean

    if not secrets.compare_digest(token, webhook_token):
        print("Token không hợp lệ")
        raise HTTPException(status_code=401, detail="Token không hợp lệ")

    # Chống trùng lặp 
    transaction_id = str(payload.id)
    tx_ref = db.collection("sepay_transactions").document(transaction_id)
    tx_doc = tx_ref.get()
    
    if tx_doc.exists:
        print(f"Giao dịch ID {transaction_id} đã được xử lý trước đó.")
        return {"success": True}

    # Chỉ xử lý giao dịch tiền vào (in)
    if payload.transferType != "in":
        print(f"Bỏ qua giao dịch tiền ra (out) với ID: {transaction_id}")
        tx_ref.set({
            "id": payload.id,
            "gateway": payload.gateway,
            "transactionDate": payload.transactionDate,
            "accountNumber": payload.accountNumber,
            "subAccount": payload.subAccount,
            "code": payload.code,
            "content": payload.content,
            "transferType": payload.transferType,
            "description": payload.description,
            "transferAmount": payload.transferAmount,
            "accumulated": payload.accumulated,
            "referenceCode": payload.referenceCode,
            "processed_at": datetime.now(),
            "status": "ignored_outflow"
        })
        return {"success": True}

    # Tìm mã đơn hàng từ trường code hoặc trích xuất từ nội dung chuyển khoản
    order_code = payload.code.strip() if payload.code else None
    
    if not order_code:
        # Tìm mã đơn hàng từ nội dung chuyển khoản 
        search_text = f"{payload.content} {payload.description or ''}"
        match = re.search(r"\b(EZ\d{4,16})\b", search_text, re.IGNORECASE)
        if match:
            order_code = match.group(1).upper()
            print(f"Trích xuất được mã đơn hàng từ nội dung: {order_code}")

    if not order_code:
        print(f"Không thể tìm thấy mã đơn hàng từ giao dịch ID: {transaction_id}")
        tx_ref.set({
            "id": payload.id,
            "gateway": payload.gateway,
            "transactionDate": payload.transactionDate,
            "accountNumber": payload.accountNumber,
            "subAccount": payload.subAccount,
            "code": payload.code,
            "content": payload.content,
            "transferType": payload.transferType,
            "description": payload.description,
            "transferAmount": payload.transferAmount,
            "accumulated": payload.accumulated,
            "referenceCode": payload.referenceCode,
            "processed_at": datetime.now(),
            "status": "failed_no_order_code"
        })
        return {"success": True}

    # Truy vấn tất cả các đơn hàng tương ứng trong Firestore theo mã đơn hàng
    orders_ref = db.collection("orders")
    orders_docs = orders_ref.where("orderCode", "==", order_code).get()

    if not orders_docs or len(orders_docs) == 0:
        print(f"Không tìm thấy đơn hàng tương ứng với mã đơn: {order_code}")
        tx_ref.set({
            "id": payload.id,
            "gateway": payload.gateway,
            "transactionDate": payload.transactionDate,
            "accountNumber": payload.accountNumber,
            "subAccount": payload.subAccount,
            "code": payload.code,
            "content": payload.content,
            "transferType": payload.transferType,
            "description": payload.description,
            "transferAmount": payload.transferAmount,
            "accumulated": payload.accumulated,
            "referenceCode": payload.referenceCode,
            "processed_at": datetime.now(),
            "status": "failed_order_not_found",
            "order_code": order_code
        })
        return {"success": True}
    target_order = None
    
    # Ưu tiên lọc các đơn hàng chưa hoàn thành (status != "completed")
    pending_orders = [doc for doc in orders_docs if doc.to_dict().get("status") != "completed"]
    
    if pending_orders:
        # Ưu tiên khớp đơn hàng khớp chính xác số tiền chuyển khoản
        matched_amount_orders = [
            doc for doc in pending_orders 
            if doc.to_dict().get("totalAmount") == payload.transferAmount
        ]
        if matched_amount_orders:
            # Lấy đơn khớp số tiền mới nhất theo thời gian tạo
            target_order = max(matched_amount_orders, key=lambda x: x.to_dict().get("createdAt") or datetime.min)
        else:
            # Nếu không khớp số tiền, lấy đơn mới nhất
            target_order = max(pending_orders, key=lambda x: x.to_dict().get("createdAt") or datetime.min)
    else:
        # Nếu tất cả đã hoàn thành, lấy đơn hoàn thành mới nhất
        completed_orders = [doc for doc in orders_docs if doc.to_dict().get("status") == "completed"]
        if completed_orders:
            target_order = max(completed_orders, key=lambda x: x.to_dict().get("createdAt") or datetime.min)

    if not target_order:
        target_order = orders_docs[0]

    order_doc = target_order
    current_data = order_doc.to_dict()
    current_status = current_data.get("status")

    if current_status == "completed":
        print(f"Đơn hàng {order_code} đã hoàn thành trước đó.")
        tx_ref.set({
            "id": payload.id,
            "gateway": payload.gateway,
            "transactionDate": payload.transactionDate,
            "accountNumber": payload.accountNumber,
            "subAccount": payload.subAccount,
            "code": payload.code,
            "content": payload.content,
            "transferType": payload.transferType,
            "description": payload.description,
            "transferAmount": payload.transferAmount,
            "accumulated": payload.accumulated,
            "referenceCode": payload.referenceCode,
            "processed_at": datetime.now(),
            "status": "order_already_completed",
            "order_id": order_doc.id,
            "order_code": order_code
        })
        return {"success": True}

    # Cập nhật trạng thái đơn hàng sang completed
    try:
        order_doc.reference.update({
            "status": "completed",
            "confirmed_at": datetime.now(),
            "payment_method": "SePay Webhook",
            "payment_details": {
                "transaction_id": payload.id,
                "gateway": payload.gateway,
                "accountNumber": payload.accountNumber,
                "transferAmount": payload.transferAmount,
                "referenceCode": payload.referenceCode,
                "transactionDate": payload.transactionDate
            }
        })
        print(f"Cập nhật trạng thái thành công cho đơn hàng: {order_code}")

        # Lưu lịch sử giao dịch webhook thành công
        tx_ref.set({
            "id": payload.id,
            "gateway": payload.gateway,
            "transactionDate": payload.transactionDate,
            "accountNumber": payload.accountNumber,
            "subAccount": payload.subAccount,
            "code": payload.code,
            "content": payload.content,
            "transferType": payload.transferType,
            "description": payload.description,
            "transferAmount": payload.transferAmount,
            "accumulated": payload.accumulated,
            "referenceCode": payload.referenceCode,
            "processed_at": datetime.now(),
            "status": "success",
            "order_id": order_doc.id,
            "order_code": order_code
        })
        
        # Tự động đồng bộ hiệu suất cửa hàng sau khi có đơn thanh toán thành công
        background_tasks.add_task(sync_shop_overall_performance, current_data.get("sellerId"))
        
        return {"success": True}

    except Exception as e:
        print(f"Lỗi khi cập nhật Firestore: {str(e)}")
        raise HTTPException(status_code=500, detail="Nổ sever, không cập nhật lên Firestone đc ")



# API sinh mã QR động dựa trên thông tin ngân hàng của người bán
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
        user_doc = db.collection('users').document(seller_id).get()
        if not user_doc.exists:
            raise HTTPException(status_code=404, detail="Người bán chưa cấu hình ngân hàng")
        
        user_data = user_doc.to_dict()
        
        # Trích xuất dữ liệu ngân hàng
        bank_name = user_data.get("bank_name") 
        bank_no = user_data.get("bank_no")
        bank_owner = user_data.get("bank_owner")

        # Tạo link VietQR 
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
async def confirm_payment_from_app(
    data: PaymentRequest,
    background_tasks: BackgroundTasks
):
    # Làm sạch dữ liệu đầu vào
    clean_code = data.order_code.strip().upper()
    clean_seller = data.seller_id.strip()

    print(f"--- Đang xử lý: {clean_code} từ Shop: {clean_seller} ---")

    # Truy vấn Firestore 
    orders_ref = db.collection('orders')
    query = orders_ref \
        .where('orderCode', '==', clean_code) \
        .where('sellerId', '==', clean_seller) \
        .limit(1) \
        .get()

    # Kiểm tra nếu không tồn tại mã đơn 
    if not query or len(query) == 0:
        print(f"Không tìm thấy đơn hàng: {clean_code} của Shop {clean_seller}")
        raise HTTPException(status_code=404, detail=f"Đơn hàng {clean_code} không tồn tại trên hệ thống của shop.")

    order_doc = query[0]
    current_data = order_doc.to_dict()
    current_status = current_data.get("status")

    # Xử lý logic trạng thái 
    if current_status == "completed":
        print(f"ℹĐơn hàng {clean_code} đã được xác nhận thành công.")
        return {
            "status": "already_confirmed", 
            "message": f"Đơn hàng {clean_code} đã hoàn thành thanh toán.",
            "data": current_data
        }

    # Cập nhật thành công nếu trạng thái hợp lệ
    try:
        order_doc.reference.update({
            "status": "completed",
            "confirmed_at": datetime.now(),
            "payment_method": "Auto-Verified"
        })
        print(f"Xác nhận thành công đơn hàng: {clean_code}")
        
        # Tự động đồng bộ hiệu suất cửa hàng sau khi có đơn thanh toán thành công
        background_tasks.add_task(sync_shop_overall_performance, clean_seller)
        
        return {
            "status": "success", 
            "message": f"Đơn hàng {clean_code} đã được xác nhận thành công."
        }
    except Exception as e:
        print(f"Lỗi khi cập nhật Firestore: {str(e)}")
        raise HTTPException(status_code=500, detail="Lỗi hệ thống khi cập nhật đơn hàng")