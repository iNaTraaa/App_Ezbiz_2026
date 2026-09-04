from fastapi import APIRouter, HTTPException, Request, Depends, BackgroundTasks
from fastapi.security import APIKeyHeader
from app.core.database import (
    sepay_transactions_collection,
    orders_collection,
    fnb_orders_collection,
    fnb_tables_collection,
    users_collection,
    redis_client,
)
from app.core.fnb.tables.router import invalidate_fnb_tables_cache
from app.core.fnb.orders.router import release_tables_for_order
from datetime import datetime
from pydantic import BaseModel, Field
import re
import os
import secrets
from bson import ObjectId
from app.analysis.sync_shop_performance import sync_shop_overall_performance
from app.analysis.sync_fnb_performance import sync_fnb_overall_performance
from app.core.utils import get_seller_id
from app.core.websocket import manager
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


async def find_order_by_code(order_code: str):
    """
    Tra cứu đơn hàng theo orderCode trên cả 2 collection (grocery + F&B).

    Trả về tuple (doc, collection_name):
        - collection_name ∈ {"orders", "fnb_orders", None}
        - Ưu tiên đơn có status == "pending_confirmation" và khớp số tiền.
        - Nếu cả 2 collection đều có đơn pending khớp tiền, ưu tiên grocery (orders).
        - Nếu không có pending nào khớp tiền, lấy đơn pending mới nhất (vẫn ưu tiên grocery).
    """
    # 1. Grocery orders
    grocery_orders = await orders_collection.find({"orderCode": order_code}).to_list(length=100)
    for doc in grocery_orders:
        if doc.get("status") == "pending_confirmation":
            return doc, "orders"

    # 2. F&B orders
    fnb_orders = await fnb_orders_collection.find({"orderCode": order_code}).to_list(length=100)
    for doc in fnb_orders:
        if doc.get("status") == "pending_confirmation":
            return doc, "fnb_orders"

    # 3. Nếu cả 2 đều không có pending, trả về grocery mới nhất (giữ nguyên hành vi cũ)
    if grocery_orders:
        newest = max(grocery_orders, key=lambda x: x.get("createdAt") or datetime.min)
        return newest, "orders"
    if fnb_orders:
        newest = max(fnb_orders, key=lambda x: x.get("createdAt") or datetime.min)
        return newest, "fnb_orders"

    return None, None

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

    # Đẩy job xử lý webhook vào ARQ Queue
    from app.queue.enqueue import enqueue_job
    payload_dict = payload.dict() if hasattr(payload, "dict") else payload.model_dump()
    await enqueue_job("process_sepay_webhook_job", payload_dict)

    return {"success": True}

@router.get("/generate-qr/{order_id}")
async def generate_qr(order_id: str):
    try:
        # Lấy thông tin đơn hàng từ MongoDB (cả grocery + F&B)
        order_data = await orders_collection.find_one(get_id_query(order_id))
        if order_data is None:
            order_data = await fnb_orders_collection.find_one(get_id_query(order_id))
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

    # Truy vấn đơn hàng trong MongoDB (thử cả tạp hoá và F&B)
    order = await orders_collection.find_one({
        "orderCode": clean_code,
        "sellerId": clean_seller
    })
    collection_name = "orders"

    if not order:
        order = await fnb_orders_collection.find_one({
            "orderCode": clean_code,
            "sellerId": clean_seller
        })
        collection_name = "fnb_orders"

    if not order:
        print(f"Không tìm thấy đơn hàng: {clean_code} của Shop {clean_seller}")
        raise HTTPException(status_code=404, detail=f"Đơn hàng {clean_code} không tồn tại trên hệ thống của shop.")

    current_status = order.get("status")

    if current_status == "completed":
        print(f"Đơn hàng {clean_code} đã được xác nhận thành công trước đó.")
        if collection_name == "fnb_orders":
            try:
                await release_tables_for_order(str(order["_id"]), clean_seller, order_doc=order)
                print(f"Đã kiểm tra & giải phóng nhóm bàn cho đơn F&B (Already Confirmed): {clean_code}")
            except Exception as table_err:
                print(f"Lỗi khi giải phóng bàn cho đơn already_confirmed: {table_err}")

        return {
            "status": "already_confirmed", 
            "message": f"Đơn hàng {clean_code} đã hoàn thành thanh toán.",
            "data": str(order)
        }

    # Cập nhật trạng thái đơn hàng trong MongoDB
    try:
        target_collection = fnb_orders_collection if collection_name == "fnb_orders" else orders_collection
        await target_collection.update_one(
            {"_id": order["_id"]},
            {"$set": {
                "status": "completed",
                "confirmed_at": datetime.now(),
                "payment_method": "Auto-Verified"
            }}
        )
        print(f"Xác nhận thành công đơn hàng {collection_name}: {clean_code}")
        
        # Xóa cache đơn hàng của shop trong Redis
        if collection_name == "fnb_orders":
            try:
                await redis_client.delete(f"fnb_orders:{clean_seller}")
                print(f"Redis: Đã xóa cache fnb_orders cho Shop {clean_seller}")
            except Exception as cache_err:
                print(f"Redis: Lỗi xóa cache fnb_orders trong confirm-payment: {cache_err}")

            # Giải phóng toàn bộ nhóm bàn tương ứng (cả bàn chính và các bàn phụ ghép cùng)
            try:
                await release_tables_for_order(str(order["_id"]), clean_seller, order_doc=order)
                print(f"Đã giải phóng nhóm bàn cho đơn F&B thủ công: {clean_code}")
            except Exception as table_err:
                print(f"Lỗi khi giải phóng bàn ăn trong confirm-payment: {table_err}")

            # Đồng bộ hiệu suất F&B qua ARQ Queue
            amount = order.get("totalAmount", 0)
            items = order.get("items", [])
            qty = sum(item.get("quantity", 0) for item in items)
            from app.queue.enqueue import enqueue_job
            await enqueue_job("sync_fnb_performance_job", clean_seller, amount, qty)
            await enqueue_job("sync_fnb_performance_job", clean_seller)
        else:
            try:
                await redis_client.delete(f"orders:{clean_seller}")
                print(f"Redis: Đã xóa cache đơn hàng cho Shop {clean_seller}")
            except Exception as cache_err:
                print(f"Redis: Lỗi xóa cache đơn hàng trong confirm-payment: {cache_err}")
                
            # Tự động đồng bộ hiệu suất cửa hàng sau khi có đơn thanh toán thành công
            amount = order.get("totalAmount", 0)
            items = order.get("items", [])
            qty = sum(item.get("quantity", 0) for item in items)
            print(f"[Confirm Payment] Goi sync_shop_overall_performance cho seller: {clean_seller}")
            from app.queue.enqueue import enqueue_job
            await enqueue_job("sync_shop_performance_job", clean_seller, amount, qty)
            await enqueue_job("sync_shop_performance_job", clean_seller)
        
        # Phát sóng cập nhật đơn hàng thành công qua WebSocket Redis Pub/Sub
        import json
        ws_type = "order_completed" if collection_name == "orders" else "fnb_order_completed"
        await redis_client.publish(f"ws_events:{clean_seller}", json.dumps({
            "type": ws_type,
            "orderId": str(order["_id"]),
            "orderCode": clean_code,
            "status": "completed"
        }))

        # Nếu là F&B, phát sóng cập nhật sơ đồ bàn
        if collection_name == "fnb_orders":
            await redis_client.publish(f"ws_events:{clean_seller}", json.dumps({"type": "fnb_tables_updated"}))
        
        return {
            "status": "success", 
            "message": f"Đơn hàng {clean_code} đã được xác nhận thành công."
        }
    except Exception as e:
        print(f"Lỗi khi cập nhật MongoDB: {str(e)}")
        raise HTTPException(status_code=500, detail="Lỗi hệ thống khi cập nhật đơn hàng")