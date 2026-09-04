import asyncio
from datetime import datetime, timezone, timedelta

from app.core.database import fnb_orders_collection
from app.core.fnb.orders.router import invalidate_fnb_orders_cache
from app.core.websocket import manager


async def auto_cancel_expired_fnb_orders():
    """
    Tác vụ nền: tự động huỷ các fnb_orders ở trạng thái 'pending_confirmation' quá 30 phút.
    Không hoàn kho và không ghi transactions log vì F&B không quản lý kho.
    """
    print("Background Task: Khởi động trình tự động huỷ fnb_orders quá hạn (30 phút)...")
    while True:
        try:
            expiration_time = datetime.now(timezone.utc) - timedelta(minutes=30)

            cursor = fnb_orders_collection.find({
                "status": "pending_confirmation",
                "createdAt": {"$lt": expiration_time},
            })
            expired_orders = await cursor.to_list(length=200)

            for order in expired_orders:
                order_id = order["_id"]
                seller_id = order.get("sellerId")
                order_code = order.get("orderCode", "")

                print(f"Background Task: Đang xử lý tự động huỷ fnb_order {order_code} (ID: {order_id})")

                update_result = await fnb_orders_collection.update_one(
                    {"_id": order_id},
                    {"$set": {
                        "status": "cancelled",
                        "cancelled_at": datetime.now(timezone.utc),
                        "cancel_reason": "Tự động huỷ: Đơn F&B hết hạn thanh toán sau 30 phút.",
                    }}
                )

                if update_result.modified_count > 0:
                    await invalidate_fnb_orders_cache(seller_id)
                    import json
                    from app.core.database import redis_client
                    await redis_client.publish(f"ws_events:{seller_id}", json.dumps({
                        "type": "fnb_order_cancelled",
                        "orderId": str(order_id),
                        "orderCode": order_code,
                        "status": "cancelled",
                        "is_auto": True,
                    }))
                    print(f"Background Task: Huỷ thành công fnb_order {order_code}.")

        except Exception as e:
            print(f"Background Task Error (auto_cancel_expired_fnb_orders): {e}")

        await asyncio.sleep(60)
