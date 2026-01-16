from fastapi import FastAPI, HTTPException, APIRouter
from app.payment.adminservice import db, fcm

router = APIRouter()

@router.post("/notify-seller/{order_id}")
async def notify_seller(order_id: str):
    try:
        # 1. Lấy thông tin đơn hàng từ Firestore
        order_doc = db.collection('orders').document(order_id).get()
        if not order_doc.exists:
            raise HTTPException(status_code=404, detail="Đơn hàng không tồn tại")
        
        data = order_doc.to_dict()
        seller_id = data.get('sellerId')
        order_code = data.get('orderCode', 'N/A')
        amount = data.get('totalAmount', 0)

        # 2. Lấy FCM Token của người bán
        seller_doc = db.collection('sellers').document(seller_id).get()
        if not seller_doc.exists:
            raise HTTPException(status_code=404, detail="Người bán chưa đăng ký thông báo")
        
        fcm_token = seller_doc.to_dict().get('fcm_token')

        # 3. Gửi thông báo Push
        message = fcm.Message(
            notification=fcm.Notification(
                title="⚡ EzBiz: Có yêu cầu xác nhận tiền!",
                body=f"Khách báo đã chuyển {amount:,}đ cho đơn {order_code}. Na Tra kiểm tra tài khoản nhé!"
            ),
            token=fcm_token,
            data={"order_id": order_id, "type": "payment_confirmation"}
        )
        
        response = fcm.send(message)
        return {"status": "success", "message_id": response}

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))