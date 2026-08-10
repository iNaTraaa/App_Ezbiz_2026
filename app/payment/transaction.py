from fastapi import APIRouter, HTTPException, Request, Depends, BackgroundTasks
from fastapi.security import APIKeyHeader
from app.core.database import sepay_transactions_collection, orders_collection, users_collection, redis_client
from datetime import datetime
from pydantic import BaseModel, Field
import re
import os
import secrets
from bson import ObjectId
from app.analysis.sync_shop_performance import sync_shop_overall_performance
from app.core.utils import get_seller_id
router = APIRouter()



# Khai báo bảo mật APIKeyHeader để Swagger hiển thị
api_key_header = APIKeyHeader(name="Authorization", auto_error=False)

class PaymentRequest(BaseModel):
    order_code: str
    seller_id: str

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

def get_id_query(doc_id: str):
    """
    Helper để sinh query tìm kiếm theo _id, hỗ trợ cả string ID và ObjectId.
    """
    try:
        return {"_id": ObjectId(doc_id)}
    except Exception:
        return {"_id": doc_id}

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

    # Chống trùng lặp giao dịch
    transaction_id = str(payload.id)
    tx_doc = await sepay_transactions_collection.find_one({"_id": transaction_id})
    
    if tx_doc:
        print(f"Giao dịch ID {transaction_id} đã được xử lý trước đó.")
        return {"success": True}

    # Chỉ xử lý giao dịch tiền vào
    if payload.transferType != "in":
        print(f"Bỏ qua giao dịch tiền ra với ID: {transaction_id}")
        await sepay_transactions_collection.insert_one({
            "_id": transaction_id,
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
        await sepay_transactions_collection.insert_one({
            "_id": transaction_id,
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

    # Truy vấn đơn hàng trong MongoDB
    orders_cursor = orders_collection.find({"orderCode": order_code})
    orders_docs = await orders_cursor.to_list(length=100)

    if not orders_docs:
        print(f"Không tìm thấy đơn hàng tương ứng với mã đơn: {order_code}")
        await sepay_transactions_collection.insert_one({
            "_id": transaction_id,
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
    
    # Ưu tiên lọc các đơn hàng chưa hoàn thành
    pending_orders = [doc for doc in orders_docs if doc.get("status") != "completed"]
    
    if pending_orders:
        # Ưu tiên khớp đơn hàng khớp chính xác số tiền chuyển khoản
        matched_amount_orders = [
            doc for doc in pending_orders 
            if doc.get("totalAmount") == payload.transferAmount
        ]
        if matched_amount_orders:
            # Lấy đơn khớp số tiền mới nhất theo thời gian tạo
            target_order = max(matched_amount_orders, key=lambda x: x.get("createdAt") or datetime.min)
        else:
            # Nếu không khớp số tiền, lấy đơn mới nhất
            target_order = max(pending_orders, key=lambda x: x.get("createdAt") or datetime.min)
    else:
        # Nếu tất cả đã hoàn thành, lấy đơn hoàn thành mới nhất
        completed_orders = [doc for doc in orders_docs if doc.get("status") == "completed"]
        if completed_orders:
            target_order = max(completed_orders, key=lambda x: x.get("createdAt") or datetime.min)

    if not target_order:
        target_order = orders_docs[0]

    order_doc = target_order
    current_status = order_doc.get("status")

    if current_status == "completed":
        print(f"Đơn hàng {order_code} đã hoàn thành trước đó.")
        await sepay_transactions_collection.insert_one({
            "_id": transaction_id,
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
            "order_id": str(order_doc["_id"]),
            "order_code": order_code
        })
        return {"success": True}

    # Cập nhật trạng thái đơn hàng sang completed
    try:
        await orders_collection.update_one(
            {"_id": order_doc["_id"]},
            {"$set": {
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
            }}
        )
        print(f"Cập nhật trạng thái thành công cho đơn hàng: {order_code}")

        # Lưu lịch sử giao dịch webhook thành công
        await sepay_transactions_collection.insert_one({
            "_id": transaction_id,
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
            "order_id": str(order_doc["_id"]),
            "order_code": order_code
        })
        
        # Tự động đồng bộ hiệu suất cửa hàng sau khi có đơn thanh toán thành công
        background_tasks.add_task(sync_shop_overall_performance, order_doc.get("sellerId"))
        
        # Phát sóng cập nhật đơn hàng thành công qua WebSocket
        from app.core.websocket import manager
        await manager.broadcast_to_seller(order_doc.get("sellerId"), {
            "type": "order_completed",
            "orderId": str(order_doc["_id"]),
            "orderCode": order_code,
            "status": "completed"
        })
        
        return {"success": True}

    except Exception as e:
        print(f"Lỗi khi cập nhật MongoDB: {str(e)}")
        raise HTTPException(status_code=500, detail="Lỗi máy chủ khi cập nhật dữ liệu thanh toán")

@router.get("/generate-qr/{order_id}")
async def generate_qr(order_id: str):
    try:
        # Lấy thông tin đơn hàng từ MongoDB
        order_data = await orders_collection.find_one(get_id_query(order_id))
        if not order_data:
            raise HTTPException(status_code=404, detail="Không tìm thấy đơn hàng")
        
        seller_id = order_data.get("sellerId")
        amount = order_data.get("totalAmount")
        order_code = order_data.get("orderCode")

        # Lấy thông tin ngân hàng của người bán từ MongoDB
        user_data = await users_collection.find_one(get_id_query(seller_id))
        if not user_data:
            raise HTTPException(status_code=404, detail="Người bán chưa cấu hình ngân hàng")
        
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

@router.post("/confirm-payment")
async def confirm_payment_from_app(
    data: PaymentRequest,
    background_tasks: BackgroundTasks,
    seller_id: str = Depends(get_seller_id)
):
    clean_code = data.order_code.strip().upper()
    clean_seller = data.seller_id.strip()

    if seller_id != clean_seller:
        raise HTTPException(
            status_code=403,
            detail="Bạn không có quyền xác nhận thanh toán cho đơn hàng của cửa hàng khác."
        )

    print(f"--- Đang xử lý: {clean_code} từ Shop: {clean_seller} (Đã xác thực JWT) ---")

    # Truy vấn đơn hàng trong MongoDB
    order = await orders_collection.find_one({
        "orderCode": clean_code,
        "sellerId": clean_seller
    })

    if not order:
        print(f"Không tìm thấy đơn hàng: {clean_code} của Shop {clean_seller}")
        raise HTTPException(status_code=404, detail=f"Đơn hàng {clean_code} không tồn tại trên hệ thống của shop.")

    current_status = order.get("status")

    if current_status == "completed":
        print(f"Đơn hàng {clean_code} đã được xác nhận thành công.")
        return {
            "status": "already_confirmed", 
            "message": f"Đơn hàng {clean_code} đã hoàn thành thanh toán.",
            "data": serialize_value(order) if "serialize_value" in globals() else str(order)
        }

    # Cập nhật trạng thái đơn hàng trong MongoDB
    try:
        await orders_collection.update_one(
            {"_id": order["_id"]},
            {"$set": {
                "status": "completed",
                "confirmed_at": datetime.now(),
                "payment_method": "Auto-Verified"
            }}
        )
        print(f"Xác nhận thành công đơn hàng: {clean_code}")
        
        # Xóa cache đơn hàng của shop trong Redis
        try:
            await redis_client.delete(f"orders:{clean_seller}")
            print(f"Redis: Đã xóa cache đơn hàng cho Shop {clean_seller}")
        except Exception as cache_err:
            print(f"Redis: Lỗi xóa cache đơn hàng trong confirm-payment: {cache_err}")
            
        # Tự động đồng bộ hiệu suất cửa hàng sau khi có đơn thanh toán thành công
        background_tasks.add_task(sync_shop_overall_performance, clean_seller)
        
        # Phát sóng cập nhật đơn hàng thành công qua WebSocket
        from app.core.websocket import manager
        await manager.broadcast_to_seller(clean_seller, {
            "type": "order_completed",
            "orderId": str(order["_id"]),
            "orderCode": clean_code,
            "status": "completed"
        })
        
        return {
            "status": "success", 
            "message": f"Đơn hàng {clean_code} đã được xác nhận thành công."
        }
    except Exception as e:
        print(f"Lỗi khi cập nhật MongoDB: {str(e)}")
        raise HTTPException(status_code=500, detail="Lỗi hệ thống khi cập nhật đơn hàng")