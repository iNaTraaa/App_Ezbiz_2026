import urllib.parse
from datetime import datetime, timezone, timedelta
from typing import Optional, Literal
from fastapi import APIRouter, HTTPException, Depends
from pydantic import BaseModel, Field

from app.core.database import (
    subscription_plans_collection,
    subscription_orders_collection,
    admin_bank_config_collection,
    users_collection,
)
from app.core.utils import get_current_user

router = APIRouter(prefix="/api/subscriptions", tags=["Gói Dịch Vụ Subscription"])

class CheckoutSubscriptionRequest(BaseModel):
    planId: Literal["starter", "pro"] = Field(..., description="Mã gói dịch vụ muốn mua (starter | pro)")
    durationMonths: int = Field(1, ge=1, le=24, description="Số tháng đăng ký (ví dụ: 1, 3, 6, 12)")

@router.get("/plans")
async def get_public_subscription_plans():
    cursor = subscription_plans_collection.find({"isActive": True, "isDeleted": {"$ne": True}}).sort("order", 1)
    plans = await cursor.to_list(length=100)
    
    result = []
    for p in plans:
        result.append({
            "id": str(p["_id"]),
            "planId": p.get("planId"),
            "name": p.get("name"),
            "price": p.get("price", 0),
            "durationMonths": p.get("durationMonths", 1),
            "description": p.get("description", ""),
            "features": p.get("features", []),
            "isPopular": p.get("isPopular", False),
            "order": p.get("order", 0)
        })
        
    return {
        "success": True,
        "data": result
    }

@router.get("/my-status")
async def get_my_subscription_status(current_user: dict = Depends(get_current_user)):
    now = datetime.now(timezone.utc)
    sub = current_user.get("subscription", {})
    if not sub:
        return {
            "success": True,
            "data": {
                "userId": str(current_user["_id"]),
                "email": current_user.get("email"),
                "fullName": current_user.get("fullName", ""),
                "planType": "trial",
                "status": "expired",
                "expiresAt": None,
                "daysRemaining": 0
            }
        }

    plan_type = sub.get("planType", "trial")
    raw_status = sub.get("status", "active")
    raw_expires = sub.get("expiresAt")

    expires_at = None
    if raw_expires:
        if isinstance(raw_expires, str):
            try:
                expires_at = datetime.fromisoformat(raw_expires.replace("Z", "+00:00"))
            except Exception:
                expires_at = None
        elif isinstance(raw_expires, datetime):
            expires_at = raw_expires

        # Chuẩn hóa timezone-aware UTC để so sánh không bị lỗi lệch offset
        if expires_at:
            if expires_at.tzinfo is None:
                expires_at = expires_at.replace(tzinfo=timezone.utc)
            else:
                expires_at = expires_at.astimezone(timezone.utc)

    days_remaining = 0
    if expires_at:
        delta = expires_at - now
        days_remaining = max(0, delta.days if delta.total_seconds() > 0 else 0)
        if expires_at <= now:
            raw_status = "expired"

    has_active_plan = (raw_status == "active" and days_remaining > 0)

    # Lấy thông tin chi tiết của gói cước từ database
    plan_doc = await subscription_plans_collection.find_one({"planId": plan_type})
    current_plan_details = None
    if plan_doc:
        current_plan_details = {
            "planId": plan_doc.get("planId"),
            "name": plan_doc.get("name"),
            "price": plan_doc.get("price", 0),
            "durationMonths": plan_doc.get("durationMonths", 1),
            "description": plan_doc.get("description", ""),
            "features": plan_doc.get("features", []),
            "isPopular": plan_doc.get("isPopular", False)
        }

    return {
        "success": True,
        "data": {
            "userId": str(current_user["_id"]),
            "email": current_user.get("email"),
            "fullName": current_user.get("fullName", ""),
            "planType": plan_type,
            "status": raw_status,
            "expiresAt": expires_at.isoformat() if expires_at else None,
            "daysRemaining": days_remaining,
            "hasActivePlan": has_active_plan,
            "currentPlanDetails": current_plan_details
        }
    }

@router.get("/orders/{order_code}")
async def get_subscription_order_status(
    order_code: str,
    current_user: dict = Depends(get_current_user)
):
    order = await subscription_orders_collection.find_one({
        "orderCode": order_code.strip().upper(),
        "userId": str(current_user["_id"])
    })
    if not order:
        raise HTTPException(status_code=404, detail="Không tìm thấy đơn hàng gói cước này.")

    return {
        "success": True,
        "data": {
            "orderCode": order.get("orderCode"),
            "planId": order.get("planId"),
            "planName": order.get("planName"),
            "amount": order.get("amount"),
            "status": order.get("status", "pending"),
            "createdAt": order.get("createdAt").isoformat() if isinstance(order.get("createdAt"), datetime) else order.get("createdAt"),
            "paidAt": order.get("paidAt").isoformat() if isinstance(order.get("paidAt"), datetime) else order.get("paidAt")
        }
    }

@router.post("/checkout")
async def checkout_subscription(
    req: CheckoutSubscriptionRequest,
    current_user: dict = Depends(get_current_user)
):
    # Kiểm tra gói dịch vụ
    plan = await subscription_plans_collection.find_one({"planId": req.planId, "isActive": True})
    if not plan:
        raise HTTPException(status_code=404, detail="Gói dịch vụ không tồn tại hoặc tạm ngưng cung cấp.")

    # Lấy cấu hình tài khoản ngân hàng của Admin
    setting = await admin_bank_config_collection.find_one({"key": "admin_bank_config"})
    if not setting or "value" not in setting:
        raise HTTPException(
            status_code=500,
            detail="Hệ thống chưa cấu hình tài khoản ngân hàng nhận thanh toán. Vui lòng liên hệ Admin."
        )
    bank_cfg = setting["value"]
    bank_code = bank_cfg.get("bankShortName") or bank_cfg.get("bankCode")
    account_number = bank_cfg.get("accountNumber")
    account_owner = bank_cfg.get("accountOwner")

    # Tính toán tổng số tiền thanh toán
    unit_price = int(plan.get("price", 0))
    total_amount = unit_price * req.durationMonths
    if total_amount <= 0:
        raise HTTPException(status_code=400, detail="Không thể tạo thanh toán cho gói có giá trị 0đ.")

    # Sinh mã thanh toán duy nhất (Ví dụ: SUB928374)
    now = datetime.now(timezone.utc)
    order_suffix = str(int(now.timestamp()))[-6:]
    order_code = f"SUB{order_suffix}"

    # Lưu đơn hàng gói cước vào MongoDB (collection subscription_orders)
    sub_order_doc = {
        "orderCode": order_code,
        "userId": str(current_user["_id"]),
        "userEmail": current_user.get("email"),
        "userName": current_user.get("fullName", ""),
        "planId": req.planId,
        "planName": plan.get("name"),
        "durationMonths": req.durationMonths,
        "amount": total_amount,
        "status": "pending",  # "pending" | "completed" | "expired"
        "createdAt": now,
        "expiresAt": now + timedelta(minutes=15) # Hạn thanh toán 15 phút
    }
    await subscription_orders_collection.insert_one(sub_order_doc)

    # Tạo đường dẫn VietQR chuẩn
    encoded_owner = urllib.parse.quote(account_owner)
    encoded_info = urllib.parse.quote(order_code)
    qr_url = f"https://img.vietqr.io/image/{bank_code}-{account_number}-compact2.png?amount={total_amount}&addInfo={encoded_info}&accountName={encoded_owner}"

    return {
        "success": True,
        "message": "Tạo yêu cầu thanh toán thành công",
        "data": {
            "orderCode": order_code,
            "planId": req.planId,
            "planName": plan.get("name"),
            "durationMonths": req.durationMonths,
            "amount": total_amount,
            "qrUrl": qr_url,
            "bankInfo": {
                "bankCode": bank_code,
                "bankName": bank_cfg.get("bankFullName", bank_code),
                "accountNumber": account_number,
                "accountOwner": account_owner,
                "transferContent": order_code
            },
            "expiresAt": (now + timedelta(minutes=15)).isoformat()
        }
    }
