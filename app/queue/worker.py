import json
import re
from datetime import datetime
from arq.cron import cron
from pymongo.errors import DuplicateKeyError
from app.queue.settings import arq_redis_settings

from app.core.database import (
    redis_client,
    sepay_transactions_collection,
    orders_collection,
    fnb_orders_collection,
)
from app.payment.transaction import find_order_by_code
from app.core.fnb.orders.router import release_tables_for_order
from app.analysis.sync_shop_performance import sync_shop_overall_performance
from app.analysis.sync_fnb_performance import sync_fnb_overall_performance
from app.auth.otp import send_otp_email
from app.auth.forgot_password import send_reset_otp_email


async def _safe_insert_sepay_tx(doc: dict):
    try:
        await sepay_transactions_collection.insert_one(doc)
    except DuplicateKeyError:
        print(f"ARQ Worker: Giao dịch ID {doc.get('_id')} đã được ghi nhận bởi job khác. Bỏ qua.")


async def process_sepay_webhook_job(ctx, payload_dict: dict):
    """
    ARQ Worker Job xử lý webhook thanh toán SePay bất đồng bộ.
    """
    transaction_id = str(payload_dict.get("id"))
    print(f"ARQ Worker: Bắt đầu xử lý SePay webhook transaction ID {transaction_id}...")

    # Chống trùng lặp (Idempotency): Kiểm tra xem transaction_id đã được ghi nhận trong sepay_transactions chưa
    existing_tx = await sepay_transactions_collection.find_one({"_id": transaction_id})
    if existing_tx:
        print(f"ARQ Worker: Giao dịch ID {transaction_id} đã xử lý trước đó. Bỏ qua.")
        return {"status": "already_processed"}

    transfer_type = payload_dict.get("transferType")
    if transfer_type != "in":
        print(f"ARQ Worker: Bỏ qua giao dịch tiền ra với ID: {transaction_id}")
        await _safe_insert_sepay_tx({
            "_id": transaction_id,
            "id": payload_dict.get("id"),
            "gateway": payload_dict.get("gateway"),
            "transactionDate": payload_dict.get("transactionDate"),
            "accountNumber": payload_dict.get("accountNumber"),
            "subAccount": payload_dict.get("subAccount"),
            "code": payload_dict.get("code"),
            "content": payload_dict.get("content"),
            "transferType": transfer_type,
            "description": payload_dict.get("description"),
            "transferAmount": payload_dict.get("transferAmount"),
            "accumulated": payload_dict.get("accumulated"),
            "referenceCode": payload_dict.get("referenceCode"),
            "processed_at": datetime.now(),
            "status": "ignored_outflow"
        })
        return {"status": "ignored_outflow"}

    # Tìm mã đơn hàng từ trường code hoặc trích xuất từ nội dung chuyển khoản
    code_raw = payload_dict.get("code")
    order_code = code_raw.strip() if code_raw else None
    
    if not order_code:
        search_text = f"{payload_dict.get('content', '')} {payload_dict.get('description', '') or ''}"
        match = re.search(r"\b(EZ\d{4,16})\b", search_text, re.IGNORECASE)
        if match:
            order_code = match.group(1).upper()
            print(f"ARQ Worker: Trích xuất được mã đơn hàng từ nội dung: {order_code}")

    if not order_code:
        print(f"ARQ Worker: Không tìm thấy mã đơn hàng từ giao dịch ID: {transaction_id}")
        await _safe_insert_sepay_tx({
            "_id": transaction_id,
            "id": payload_dict.get("id"),
            "gateway": payload_dict.get("gateway"),
            "transactionDate": payload_dict.get("transactionDate"),
            "accountNumber": payload_dict.get("accountNumber"),
            "subAccount": payload_dict.get("subAccount"),
            "code": payload_dict.get("code"),
            "content": payload_dict.get("content"),
            "transferType": transfer_type,
            "description": payload_dict.get("description"),
            "transferAmount": payload_dict.get("transferAmount"),
            "accumulated": payload_dict.get("accumulated"),
            "referenceCode": payload_dict.get("referenceCode"),
            "processed_at": datetime.now(),
            "status": "failed_no_order_code"
        })
        return {"status": "failed_no_order_code"}

    # Truy vấn đơn hàng trong MongoDB
    order_doc, collection_name = await find_order_by_code(order_code)

    if not order_doc or not collection_name:
        print(f"ARQ Worker: Không tìm thấy đơn hàng tương ứng với mã: {order_code}")
        await _safe_insert_sepay_tx({
            "_id": transaction_id,
            "id": payload_dict.get("id"),
            "gateway": payload_dict.get("gateway"),
            "transactionDate": payload_dict.get("transactionDate"),
            "accountNumber": payload_dict.get("accountNumber"),
            "subAccount": payload_dict.get("subAccount"),
            "code": payload_dict.get("code"),
            "content": payload_dict.get("content"),
            "transferType": transfer_type,
            "description": payload_dict.get("description"),
            "transferAmount": payload_dict.get("transferAmount"),
            "accumulated": payload_dict.get("accumulated"),
            "referenceCode": payload_dict.get("referenceCode"),
            "processed_at": datetime.now(),
            "status": "failed_order_not_found",
            "order_code": order_code
        })
        return {"status": "failed_order_not_found"}

    current_status = order_doc.get("status")
    if current_status == "completed":
        print(f"ARQ Worker: Đơn hàng {order_code} đã hoàn thành trước đó.")
        await _safe_insert_sepay_tx({
            "_id": transaction_id,
            "id": payload_dict.get("id"),
            "gateway": payload_dict.get("gateway"),
            "transactionDate": payload_dict.get("transactionDate"),
            "accountNumber": payload_dict.get("accountNumber"),
            "subAccount": payload_dict.get("subAccount"),
            "code": payload_dict.get("code"),
            "content": payload_dict.get("content"),
            "transferType": transfer_type,
            "description": payload_dict.get("description"),
            "transferAmount": payload_dict.get("transferAmount"),
            "accumulated": payload_dict.get("accumulated"),
            "referenceCode": payload_dict.get("referenceCode"),
            "processed_at": datetime.now(),
            "status": "order_already_completed",
            "order_id": str(order_doc["_id"]),
            "order_code": order_code,
            "business_type": collection_name
        })
        return {"status": "order_already_completed"}

    # Cập nhật đơn hàng sang completed nguyên tử (chỉ update nếu status chưa completed)
    payment_details = {
        "transaction_id": payload_dict.get("id"),
        "gateway": payload_dict.get("gateway"),
        "accountNumber": payload_dict.get("accountNumber"),
        "transferAmount": payload_dict.get("transferAmount"),
        "referenceCode": payload_dict.get("referenceCode"),
        "transactionDate": payload_dict.get("transactionDate"),
    }
    target_collection = fnb_orders_collection if collection_name == "fnb_orders" else orders_collection
    seller_id = order_doc.get("sellerId")

    update_result = await target_collection.update_one(
        {"_id": order_doc["_id"], "status": {"$ne": "completed"}},
        {"$set": {
            "status": "completed",
            "confirmed_at": datetime.now(),
            "payment_method": "SePay Webhook",
            "payment_details": payment_details,
        }}
    )

    if update_result.modified_count == 0:
        print(f"ARQ Worker: Đơn hàng {order_code} đã được xử lý bởi job song song khác. Bỏ qua.")
        return {"status": "order_already_completed"}

    print(f"ARQ Worker: Cập nhật thành công đơn hàng {order_code} sang completed.")

    # Giải phóng bàn nếu là F&B
    if collection_name == "fnb_orders":
        try:
            await release_tables_for_order(str(order_doc["_id"]), seller_id, order_doc=order_doc)
            print(f"ARQ Worker: Đã tự động giải phóng bàn cho đơn F&B {order_code}")
        except Exception as table_err:
            print(f"ARQ Worker: Lỗi giải phóng bàn: {table_err}")

    # Ghi nhận bản ghi giao dịch thành công (an toàn với DuplicateKeyError)
    await _safe_insert_sepay_tx({
        "_id": transaction_id,
        "id": payload_dict.get("id"),
        "gateway": payload_dict.get("gateway"),
        "transactionDate": payload_dict.get("transactionDate"),
        "accountNumber": payload_dict.get("accountNumber"),
        "subAccount": payload_dict.get("subAccount"),
        "code": payload_dict.get("code"),
        "content": payload_dict.get("content"),
        "transferType": transfer_type,
        "description": payload_dict.get("description"),
        "transferAmount": payload_dict.get("transferAmount"),
        "accumulated": payload_dict.get("accumulated"),
        "referenceCode": payload_dict.get("referenceCode"),
        "processed_at": datetime.now(),
        "status": "success",
        "order_id": str(order_doc["_id"]),
        "order_code": order_code,
        "business_type": collection_name,
    })

    # Đồng bộ hiệu suất
    amount = order_doc.get("totalAmount", 0)
    items = order_doc.get("items", [])
    qty = sum(item.get("quantity", 0) for item in items)
    if collection_name == "orders":
        await sync_shop_overall_performance(seller_id, amount, qty)
        await sync_shop_overall_performance(seller_id)
    else:
        await sync_fnb_overall_performance(seller_id, amount, qty)
        await sync_fnb_overall_performance(seller_id)

    # Publish sự kiện WebSocket qua Redis Pub/Sub
    ws_type = "order_completed" if collection_name == "orders" else "fnb_order_completed"
    ws_event = {
        "type": ws_type,
        "orderId": str(order_doc["_id"]),
        "orderCode": order_code,
        "status": "completed",
    }
    await redis_client.publish(f"ws_events:{seller_id}", json.dumps(ws_event))
    print(f"ARQ Worker: Đã publish Redis WebSocket event cho seller {seller_id}")

    return {"status": "success", "order_code": order_code}


async def sync_shop_performance_job(ctx, seller_id: str = None, order_amount: float = 0, order_qty: int = 0):
    """
    ARQ Worker Job đồng bộ hiệu suất Shop bán lẻ.
    Nếu order_amount == 0 và order_qty == 0 (Full re-sync), áp dụng debounce lock Redis 10s.
    """
    if seller_id and order_amount == 0 and order_qty == 0:
        lock_key = f"fullsync_pending:{seller_id}"
        acquired = await redis_client.set(lock_key, "1", ex=10, nx=True)
        if not acquired:
            print(f"ARQ Worker: Full re-sync cho Shop {seller_id} đang chờ/vừa chạy. Bỏ qua duplicate.")
            return {"status": "debounced"}

    await sync_shop_overall_performance(seller_id, order_amount, order_qty)
    return {"status": "success"}


async def sync_fnb_performance_job(ctx, seller_id: str = None, order_amount: float = 0, order_qty: int = 0):
    """
    ARQ Worker Job đồng bộ hiệu suất Shop F&B.
    """
    if seller_id and order_amount == 0 and order_qty == 0:
        lock_key = f"fullsync_pending_fnb:{seller_id}"
        acquired = await redis_client.set(lock_key, "1", ex=10, nx=True)
        if not acquired:
            print(f"ARQ Worker: Full re-sync cho F&B Shop {seller_id} đang chờ/vừa chạy. Bỏ qua duplicate.")
            return {"status": "debounced"}

    await sync_fnb_overall_performance(seller_id, order_amount, order_qty)
    return {"status": "success"}


async def send_otp_email_job(ctx, email: str, otp: str):
    """
    ARQ Worker Job gửi email OTP.
    """
    await send_otp_email(email, otp)
    print(f"ARQ Worker: Đã gửi email OTP tới {email}")
    return {"status": "success"}


async def send_reset_otp_email_job(ctx, email: str, otp: str):
    """
    ARQ Worker Job gửi email Reset OTP.
    """
    await send_reset_otp_email(email, otp)
    print(f"ARQ Worker: Đã gửi email Reset OTP tới {email}")
    return {"status": "success"}


async def auto_cancel_expired_orders_job(ctx):
    """
    ARQ Cron Job chạy định kỳ mỗi 60 giây để hủy các đơn quá 30 phút chưa thanh toán.
    """
    from app.core.orders.router import run_auto_cancel_expired_orders_once
    await run_auto_cancel_expired_orders_once()


async def startup(ctx):
    print("ARQ Worker: Khởi động Worker Process thành công!")


async def shutdown(ctx):
    print("ARQ Worker: Đóng Worker Process thành công!")


class WorkerSettings:
    functions = [
        process_sepay_webhook_job,
        sync_shop_performance_job,
        sync_fnb_performance_job,
        send_otp_email_job,
        send_reset_otp_email_job,
    ]
    cron_jobs = [
        cron(auto_cancel_expired_orders_job, minute=None, second=0)
    ]
    on_startup = startup
    on_shutdown = shutdown
    redis_settings = arq_redis_settings
    max_jobs = 20
    job_timeout = 300
    max_tries = 3

