import re
from datetime import datetime, timezone, timedelta
from typing import Optional, Literal
from fastapi import APIRouter, HTTPException, Depends, Query
from pydantic import BaseModel, Field
from dateutil.relativedelta import relativedelta

from app.core.database import users_collection, subscription_plans_collection, admin_bank_config_collection
from app.auth.verify_bank import verify_bank_account, BankVerifyRequest, get_bank_list
from app.core.utils import get_id_query, require_super_admin

router = APIRouter(prefix="/api/admin", tags=["Super Admin & Subscription"])

class SubscriptionUpdateSchema(BaseModel):
    planType: Literal["trial", "starter", "pro"]
    durationMonths: int = Field(..., gt=0, le=120, description="Số tháng gia hạn (1, 3, 6, 12, ...)")
    note: Optional[str] = ""

class ToggleStatusSchema(BaseModel):
    isActive: bool
    reason: Optional[str] = ""

class SubscriptionPlanCreateSchema(BaseModel):
    planId: str = Field(..., description="Mã định danh gói duy nhất (ví dụ: enterprise, vip...)")
    name: str = Field(..., description="Tên hiển thị của gói")
    price: float = Field(..., ge=0, description="Giá gói tính theo VNĐ")
    durationMonths: int = Field(1, ge=0, description="Thời hạn sử dụng mặc định (tháng)")
    description: Optional[str] = Field("", description="Mô tả ngắn về gói")
    features: list[str] = Field(default_factory=list, description="Danh sách các tính năng/quyền lợi của gói")
    isPopular: Optional[bool] = Field(False, description="Đánh dấu là gói phổ biến/nổi bật")
    isActive: Optional[bool] = Field(True, description="Kích hoạt bán ngay lập tức")
    order: Optional[int] = Field(None, description="Thứ tự hiển thị trên bảng giá. Nếu để trống hoặc trùng, hệ thống sẽ tự động gán vị trí tiếp theo.")

class SubscriptionPlanPatchSchema(BaseModel):
    name: Optional[str] = None
    price: Optional[float] = None
    durationMonths: Optional[int] = None
    description: Optional[str] = None
    features: Optional[list[str]] = None
    isPopular: Optional[bool] = None
    isActive: Optional[bool] = None
    order: Optional[int] = None

class PlansReorderSchema(BaseModel):
    planIds: list[str] = Field(..., min_items=1, description="Danh sách các mã planId hoặc ObjectId theo thứ tự mong muốn từ trên xuống dưới (vị trí 1, 2, 3...)")

class AdminBankConfigSchema(BaseModel):
    bankCode: str = Field(..., description="Mã ngân hàng (ví dụ: MB, VCB, ICB, ACB...)")
    accountNumber: str = Field(..., description="Số tài khoản ngân hàng")
    accountOwner: Optional[str] = Field(None, description="Tên chủ tài khoản (nếu để trống, hệ thống sẽ tự tra cứu)")
    verifyBeforeSave: Optional[bool] = Field(True, description="Tự động gọi verify-bank để xác thực chủ tài khoản")

def parse_iso_or_datetime(val) -> Optional[datetime]:
    if not val:
        return None
    if isinstance(val, datetime):
        if val.tzinfo is None:
            return val.replace(tzinfo=timezone.utc)
        return val
    if isinstance(val, str):
        try:
            dt = datetime.fromisoformat(val.replace("Z", "+00:00"))
            if dt.tzinfo is None:
                return dt.replace(tzinfo=timezone.utc)
            return dt
        except Exception:
            return None
    return None

def compute_subscription_info(sub_dict: Optional[dict], now: datetime) -> dict:
    if not sub_dict:
        return {
            "planType": "trial",
            "status": "expired",
            "expiresAt": None,
            "daysRemaining": 0
        }

    plan_type = sub_dict.get("planType", "trial")
    raw_status = sub_dict.get("status", "active")
    raw_expires = sub_dict.get("expiresAt")
    expires_dt = parse_iso_or_datetime(raw_expires)

    if not expires_dt:
        return {
            "planType": plan_type,
            "status": raw_status,
            "expiresAt": None,
            "daysRemaining": 0
        }

    delta = expires_dt - now
    days_remaining = max(0, delta.days if delta.total_seconds() > 0 else 0)

    # Nếu ngày hết hạn đã qua, status chuyển sang expired
    if expires_dt <= now:
        effective_status = "expired"
    else:
        effective_status = raw_status

    return {
        "planType": plan_type,
        "status": effective_status,
        "startDate": sub_dict.get("startDate"),
        "expiresAt": expires_dt.isoformat(),
        "autoRenew": sub_dict.get("autoRenew", False),
        "daysRemaining": days_remaining
    }

@router.get("/dashboard-stats")
async def get_dashboard_stats(admin_user: dict = Depends(require_super_admin)):
    now = datetime.now(timezone.utc)
    soon_threshold = now + timedelta(days=7)
    start_of_month = datetime(now.year, now.month, 1, tzinfo=timezone.utc)

    # Lấy toàn bộ users để tính toán metric chính xác
    cursor = users_collection.find({})
    users = await cursor.to_list(length=100000)

    total_users = len(users)
    active_users = 0
    new_users_this_month = 0
    
    business_type_stats = {"fnb": 0, "grocery": 0}
    subscription_stats = {
        "trial": 0,
        "starter": 0,
        "pro": 0,
        "expired": 0,
        "expiringSoon": 0
    }

    for u in users:
        # Trạng thái hoạt động
        if u.get("isActive", True):
            active_users += 1

        # Người dùng mới trong tháng
        created_at = parse_iso_or_datetime(u.get("createdAt"))
        if created_at and created_at >= start_of_month:
            new_users_this_month += 1

        # Phân loại mô hình kinh doanh
        b_type = u.get("activeBusinessType", "grocery")
        if b_type == "fnb":
            business_type_stats["fnb"] += 1
        else:
            business_type_stats["grocery"] += 1

        # Thống kê gói dịch vụ
        sub = u.get("subscription")
        sub_info = compute_subscription_info(sub, now)
        plan = sub_info["planType"]
        status = sub_info["status"]

        if status == "expired":
            subscription_stats["expired"] += 1
        else:
            if plan in subscription_stats:
                subscription_stats[plan] += 1
            else:
                subscription_stats["trial"] += 1

            # Kiểm tra xem có sắp hết hạn trong 7 ngày tới không
            expires_dt = parse_iso_or_datetime(sub_info.get("expiresAt"))
            if expires_dt and now < expires_dt <= soon_threshold:
                subscription_stats["expiringSoon"] += 1

    return {
        "totalUsers": total_users,
        "activeUsers": active_users,
        "newUsersThisMonth": new_users_this_month,
        "businessTypeStats": business_type_stats,
        "subscriptionStats": subscription_stats
    }


@router.get("/users")
async def get_admin_users(
    page: int = Query(1, ge=1, description="Trang hiện tại"),
    limit: int = Query(20, ge=1, le=100, description="Số lượng mỗi trang"),
    search: Optional[str] = Query(None, description="Tìm kiếm theo fullName, email, mst"),
    businessType: Optional[str] = Query("all", description="fnb | grocery | all"),
    planType: Optional[str] = Query("all", description="trial | starter | pro | all"),
    status: Optional[str] = Query("all", description="active | expired | locked | all"),
    admin_user: dict = Depends(require_super_admin)
):
    now = datetime.now(timezone.utc)
    mongo_filter: dict = {}

    # Lọc tìm kiếm
    if search and search.strip():
        s = re.escape(search.strip())
        mongo_filter["$or"] = [
            {"fullName": {"$regex": s, "$options": "i"}},
            {"email": {"$regex": s, "$options": "i"}},
            {"mst": {"$regex": s, "$options": "i"}}
        ]

    # Lọc mô hình kinh doanh
    if businessType and businessType != "all":
        mongo_filter["activeBusinessType"] = businessType

    # Lọc trạng thái locked
    if status == "locked":
        mongo_filter["isActive"] = False
    elif status == "active":
        # isActive = True và gói chưa hết hạn
        mongo_filter["isActive"] = {"$ne": False}
        mongo_filter["$or"] = [
            {"subscription.expiresAt": {"$gt": now}},
            {"subscription.expiresAt": {"$gt": now.isoformat()}}
        ]
    elif status == "expired":
        mongo_filter["$or"] = [
            {"subscription.expiresAt": {"$lte": now}},
            {"subscription.expiresAt": {"$lte": now.isoformat()}},
            {"subscription": {"$exists": False}},
            {"subscription": None}
        ]

    # Lọc theo planType
    if planType and planType != "all":
        mongo_filter["subscription.planType"] = planType

    # Đếm tổng số lượng thoả mãn điều kiện
    total_users = await users_collection.count_documents(mongo_filter)
    total_pages = (total_users + limit - 1) // limit if total_users > 0 else 1

    skip = (page - 1) * limit
    cursor = users_collection.find(mongo_filter).sort("createdAt", -1).skip(skip).limit(limit)
    users_raw = await cursor.to_list(length=limit)

    data = []
    for u in users_raw:
        sub_info = compute_subscription_info(u.get("subscription"), now)
        created_at_dt = parse_iso_or_datetime(u.get("createdAt"))
        
        data.append({
            "id": str(u["_id"]),
            "fullName": u.get("fullName", ""),
            "email": u.get("email", ""),
            "mst": u.get("mst", ""),
            "businessType": u.get("activeBusinessType", "grocery"),
            "role": u.get("role", "user"),
            "isActive": u.get("isActive", True),
            "createdAt": created_at_dt.isoformat() if created_at_dt else None,
            "subscription": {
                "planType": sub_info["planType"],
                "status": sub_info["status"],
                "expiresAt": sub_info["expiresAt"],
                "daysRemaining": sub_info["daysRemaining"]
            }
        })

    return {
        "data": data,
        "pagination": {
            "page": page,
            "limit": limit,
            "totalUsers": total_users,
            "totalPages": total_pages
        }
    }


@router.post("/users/{user_id}/subscription")
@router.patch("/users/{user_id}/subscription")
async def update_user_subscription(
    user_id: str,
    data: SubscriptionUpdateSchema,
    admin_user: dict = Depends(require_super_admin)
):
    now = datetime.now(timezone.utc)
    query = get_id_query(user_id)
    target_user = await users_collection.find_one(query)

    if not target_user:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")

    old_sub = target_user.get("subscription", {})
    old_plan = old_sub.get("planType", "trial") if old_sub else "trial"
    old_expires_dt = parse_iso_or_datetime(old_sub.get("expiresAt")) if old_sub else None

    # Logic tính toán hạn mới:
    # Nếu đang dùng gói trả phí cùng loại và còn hạn -> cộng dồn
    # Ngược lại (trial, hết hạn, đổi gói khác) -> tính từ ngày hiện tại
    if old_expires_dt and old_expires_dt > now and old_plan == data.planType:
        new_expires_dt = old_expires_dt + relativedelta(months=data.durationMonths)
    else:
        new_expires_dt = now + relativedelta(months=data.durationMonths)

    new_subscription = {
        "planType": data.planType,
        "status": "active",
        "startDate": old_sub.get("startDate", now) if old_sub else now,
        "expiresAt": new_expires_dt,
        "autoRenew": old_sub.get("autoRenew", False) if old_sub else False,
        "lastUpdated": now,
        "updatedBy": str(admin_user.get("_id", "admin")),
        "note": data.note or ""
    }

    await users_collection.update_one(
        query,
        {"$set": {"subscription": new_subscription}}
    )

    days_remaining = max(0, (new_expires_dt - now).days)

    return {
        "success": True,
        "message": "Gia hạn gói cước thành công",
        "data": {
            "userId": str(target_user["_id"]),
            "subscription": {
                "planType": data.planType,
                "status": "active",
                "expiresAt": new_expires_dt.isoformat(),
                "daysRemaining": days_remaining
            }
        }
    }


@router.patch("/users/{user_id}/toggle-status")
async def toggle_user_status(
    user_id: str,
    data: ToggleStatusSchema,
    admin_user: dict = Depends(require_super_admin)
):
    query = get_id_query(user_id)
    target_user = await users_collection.find_one(query)

    if not target_user:
        raise HTTPException(status_code=404, detail="Không tìm thấy người dùng")

    # Không cho phép tự khóa tài khoản của chính mình (admin đang đăng nhập)
    if str(target_user["_id"]) == str(admin_user.get("_id")):
        raise HTTPException(status_code=400, detail="Không thể thay đổi trạng thái của chính tài khoản quản trị hiện tại.")

    update_payload = {
        "isActive": data.isActive,
        "statusReason": data.reason or "",
        "statusUpdatedAt": datetime.now(timezone.utc),
        "statusUpdatedBy": str(admin_user.get("_id", "admin"))
    }

    await users_collection.update_one(query, {"$set": update_payload})

    action_text = "Mở khóa" if data.isActive else "Khóa"
    return {
        "success": True,
        "message": f"Đã {action_text.lower()} tài khoản người dùng thành công",
        "isActive": data.isActive
    }


async def get_next_plan_order() -> int:
    highest = await subscription_plans_collection.find(
        {"isDeleted": {"$ne": True}}
    ).sort("order", -1).limit(1).to_list(1)
    if highest and "order" in highest[0] and isinstance(highest[0].get("order"), int):
        return highest[0]["order"] + 1
    return 1


@router.get("/plans")
async def get_all_plans_admin(
    include_deleted: bool = Query(False, description="Bao gồm cả các gói đã xóa mềm"),
    admin_user: dict = Depends(require_super_admin)
):
    query = {} if include_deleted else {"isDeleted": {"$ne": True}}
    cursor = subscription_plans_collection.find(query).sort([("order", 1), ("createdAt", 1)])
    plans = await cursor.to_list(length=100)
    for p in plans:
        p["id"] = str(p["_id"])
        p.pop("_id", None)
        if "updatedAt" in p and isinstance(p["updatedAt"], datetime):
            p["updatedAt"] = p["updatedAt"].isoformat()
    return {"success": True, "data": plans}


@router.post("/plans")
async def create_subscription_plan(
    data: SubscriptionPlanCreateSchema,
    admin_user: dict = Depends(require_super_admin)
):
    clean_plan_id = data.planId.strip().lower()
    existing = await subscription_plans_collection.find_one({"planId": clean_plan_id})
    if existing:
        raise HTTPException(
            status_code=400,
            detail=f"Mã gói dịch vụ '{clean_plan_id}' đã tồn tại. Vui lòng chọn mã khác."
        )

    # Tự động gán vị trí order thông minh tránh xung đột
    assigned_order = data.order
    if assigned_order is None or assigned_order <= 0:
        assigned_order = await get_next_plan_order()
    else:
        conflict = await subscription_plans_collection.find_one({
            "isDeleted": {"$ne": True},
            "order": assigned_order
        })
        if conflict:
            assigned_order = await get_next_plan_order()

    now = datetime.now(timezone.utc)
    plan_doc = {
        "planId": clean_plan_id,
        "name": data.name.strip(),
        "price": data.price,
        "durationMonths": data.durationMonths,
        "description": data.description.strip(),
        "features": data.features,
        "isPopular": data.isPopular,
        "isActive": data.isActive,
        "isDeleted": False,
        "order": assigned_order,
        "createdAt": now,
        "updatedAt": now,
        "createdBy": str(admin_user.get("_id", "admin"))
    }

    result = await subscription_plans_collection.insert_one(plan_doc)
    plan_doc["id"] = str(result.inserted_id)
    plan_doc.pop("_id", None)
    plan_doc["createdAt"] = plan_doc["createdAt"].isoformat()
    plan_doc["updatedAt"] = plan_doc["updatedAt"].isoformat()

    return {
        "success": True,
        "message": f"Tạo mới gói dịch vụ '{data.name}' thành công (vị trí {assigned_order})!",
        "data": plan_doc
    }


@router.put("/plans/reorder")
async def reorder_subscription_plans(
    data: PlansReorderSchema,
    admin_user: dict = Depends(require_super_admin)
):
    now = datetime.now(timezone.utc)
    for idx, pid in enumerate(data.planIds, start=1):
        clean_pid = pid.strip()
        query = {"$or": [{"planId": clean_pid}, get_id_query(clean_pid)]}
        await subscription_plans_collection.update_one(
            query,
            {"$set": {"order": idx, "updatedAt": now, "updatedBy": str(admin_user.get("_id", "admin"))}}
        )

    cursor = subscription_plans_collection.find({"isDeleted": {"$ne": True}}).sort([("order", 1), ("createdAt", 1)])
    plans = await cursor.to_list(length=100)
    for p in plans:
        p["id"] = str(p["_id"])
        p.pop("_id", None)
        if "updatedAt" in p and isinstance(p["updatedAt"], datetime):
            p["updatedAt"] = p["updatedAt"].isoformat()
        if "createdAt" in p and isinstance(p["createdAt"], datetime):
            p["createdAt"] = p["createdAt"].isoformat()

    return {
        "success": True,
        "message": f"Cập nhật thứ tự {len(data.planIds)} gói dịch vụ thành công!",
        "data": plans
    }


@router.patch("/plans/{plan_id}")
async def patch_subscription_plan(
    plan_id: str,
    data: SubscriptionPlanPatchSchema,
    admin_user: dict = Depends(require_super_admin)
):
    # Tìm kiếm theo planId hoặc ObjectId
    query = {"$or": [{"planId": plan_id}, get_id_query(plan_id)]}
    existing_plan = await subscription_plans_collection.find_one(query)
    if not existing_plan:
        raise HTTPException(status_code=404, detail="Không tìm thấy gói dịch vụ cần chỉnh sửa")

    update_fields = {k: v for k, v in data.dict(exclude_unset=True).items() if v is not None}
    if not update_fields:
        return {"success": True, "message": "Không có trường nào thay đổi"}

    update_fields["updatedAt"] = datetime.now(timezone.utc)
    update_fields["updatedBy"] = str(admin_user.get("_id", "admin"))

    await subscription_plans_collection.update_one(
        {"_id": existing_plan["_id"]},
        {"$set": update_fields}
    )

    updated_plan = await subscription_plans_collection.find_one({"_id": existing_plan["_id"]})
    updated_plan["id"] = str(updated_plan["_id"])
    updated_plan.pop("_id", None)
    if "updatedAt" in updated_plan and isinstance(updated_plan["updatedAt"], datetime):
        updated_plan["updatedAt"] = updated_plan["updatedAt"].isoformat()

    return {
        "success": True,
        "message": f"Cập nhật gói dịch vụ '{updated_plan.get('name')}' thành công",
        "data": updated_plan
    }


@router.delete("/plans/{plan_id}")
async def soft_delete_subscription_plan(
    plan_id: str,
    admin_user: dict = Depends(require_super_admin)
):
    query = {"$or": [{"planId": plan_id}, get_id_query(plan_id)]}
    existing_plan = await subscription_plans_collection.find_one(query)
    if not existing_plan:
        raise HTTPException(status_code=404, detail="Không tìm thấy gói dịch vụ cần xóa")

    if existing_plan.get("isDeleted"):
        return {
            "success": True,
            "message": f"Gói dịch vụ '{existing_plan.get('name')}' đã được xóa mềm trước đó."
        }

    now = datetime.now(timezone.utc)
    await subscription_plans_collection.update_one(
        {"_id": existing_plan["_id"]},
        {
            "$set": {
                "isDeleted": True,
                "isActive": False,
                "deletedAt": now,
                "deletedBy": str(admin_user.get("_id", "admin"))
            }
        }
    )

    return {
        "success": True,
        "message": f"Đã xóa mềm gói dịch vụ '{existing_plan.get('name')}'. Gói sẽ không còn xuất hiện trên Mobile App, những người dùng đã mua trước đó vẫn được tiếp tục sử dụng đến khi hết hạn."
    }


@router.post("/plans/{plan_id}/restore")
async def restore_subscription_plan(
    plan_id: str,
    activate: bool = Query(True, description="Tự động mở bán lại gói sau khi khôi phục (isActive: True)"),
    admin_user: dict = Depends(require_super_admin)
):
    query = {"$or": [{"planId": plan_id}, get_id_query(plan_id)]}
    existing_plan = await subscription_plans_collection.find_one(query)
    if not existing_plan:
        raise HTTPException(status_code=404, detail="Không tìm thấy gói dịch vụ cần khôi phục")

    if not existing_plan.get("isDeleted"):
        return {
            "success": True,
            "message": f"Gói dịch vụ '{existing_plan.get('name')}' hiện không ở trạng thái bị xóa mềm.",
            "data": {
                "id": str(existing_plan["_id"]),
                "planId": existing_plan.get("planId"),
                "name": existing_plan.get("name"),
                "isActive": existing_plan.get("isActive", True),
                "isDeleted": False
            }
        }

    now = datetime.now(timezone.utc)
    current_order = existing_plan.get("order")
    reassigned_order = None

    if current_order is not None and isinstance(current_order, int):
        # Kiểm tra xem có gói nào chưa bị xóa mềm đang chiếm vị trí current_order không
        conflict = await subscription_plans_collection.find_one({
            "isDeleted": {"$ne": True},
            "order": current_order,
            "_id": {"$ne": existing_plan["_id"]}
        })
        if conflict:
            reassigned_order = await get_next_plan_order()
    else:
        reassigned_order = await get_next_plan_order()

    update_payload = {
        "isDeleted": False,
        "isActive": activate,
        "updatedAt": now,
        "restoredAt": now,
        "restoredBy": str(admin_user.get("_id", "admin"))
    }
    if reassigned_order is not None:
        update_payload["order"] = reassigned_order

    await subscription_plans_collection.update_one(
        {"_id": existing_plan["_id"]},
        {
            "$set": update_payload,
            "$unset": {"deletedAt": "", "deletedBy": ""}
        }
    )

    restored_plan = await subscription_plans_collection.find_one({"_id": existing_plan["_id"]})
    restored_plan["id"] = str(restored_plan["_id"])
    restored_plan.pop("_id", None)
    if "updatedAt" in restored_plan and isinstance(restored_plan["updatedAt"], datetime):
        restored_plan["updatedAt"] = restored_plan["updatedAt"].isoformat()
    if "createdAt" in restored_plan and isinstance(restored_plan["createdAt"], datetime):
        restored_plan["createdAt"] = restored_plan["createdAt"].isoformat()
    if "restoredAt" in restored_plan and isinstance(restored_plan["restoredAt"], datetime):
        restored_plan["restoredAt"] = restored_plan["restoredAt"].isoformat()

    status_note = "và đã mở bán lại trên Mobile App" if activate else "nhưng đang tạm ẩn (isActive: false)"
    if reassigned_order is not None and current_order is not None:
        order_msg = f" (Do vị trí cũ #{current_order} đã có gói khác sử dụng nên tự động xếp vào cuối - vị trí #{reassigned_order})"
    else:
        final_order = restored_plan.get("order", current_order)
        order_msg = f" (vị trí #{final_order})"

    return {
        "success": True,
        "message": f"Khôi phục gói dịch vụ '{existing_plan.get('name')}' thành công {status_note}!{order_msg}",
        "data": restored_plan
    }




@router.get("/banks")
async def get_admin_supported_banks(admin_user: dict = Depends(require_super_admin)):
    try:
        banks = await get_bank_list()
        return {"success": True, "data": banks}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Lỗi lấy danh sách ngân hàng: {str(e)}")


@router.get("/bank-config")
async def get_admin_bank_config(admin_user: dict = Depends(require_super_admin)):
    setting = await admin_bank_config_collection.find_one({"key": "admin_bank_config"})
    if not setting or "value" not in setting:
        return {
            "success": True,
            "data": None,
            "message": "Chưa có cấu hình tài khoản ngân hàng nhận tiền."
        }
    return {
        "success": True,
        "data": setting["value"]
    }


@router.put("/bank-config")
async def update_admin_bank_config(
    data: AdminBankConfigSchema,
    admin_user: dict = Depends(require_super_admin)
):
    bank_code = data.bankCode.strip().upper()
    account_number = data.accountNumber.strip()
    account_owner = data.accountOwner.strip().upper() if data.accountOwner else ""
    bank_short_name = bank_code
    bank_full_name = ""

    # Tra cứu thông tin chi tiết ngân hàng từ danh sách BankLookup
    try:
        all_banks = await get_bank_list()
        for b in all_banks:
            # So sánh code hoặc shortName
            if (b.get("code") or "").upper() == bank_code or (b.get("shortName") or "").upper() == bank_code:
                bank_short_name = b.get("shortName") or bank_code
                bank_full_name = b.get("name") or ""
                break
    except Exception as e:
        print(f"Admin bank config: Không thể tải danh sách bank để đối chiếu tên: {e}")

    # Xác thực tài khoản với BankLookup nếu verifyBeforeSave = True
    if data.verifyBeforeSave:
        try:
            verify_res = await verify_bank_account(BankVerifyRequest(
                bank_code=bank_code,
                account_number=account_number
            ))
            if verify_res.get("success"):
                detected_owner = verify_res.get("account_name")
                if detected_owner and detected_owner != "Không rõ":
                    account_owner = detected_owner.upper()
            else:
                raise HTTPException(
                    status_code=400,
                    detail=f"Không thể xác thực số tài khoản {account_number} tại ngân hàng {bank_code}. Lỗi: {verify_res.get('msg')}"
                )
        except HTTPException:
            raise
        except Exception as e:
            print(f"Admin bank verify error: {e}")
            if not account_owner:
                raise HTTPException(
                    status_code=400,
                    detail="Không thể tự động tra cứu tên chủ tài khoản, vui lòng nhập thủ công accountOwner."
                )

    if not account_owner:
        raise HTTPException(status_code=400, detail="Vui lòng cung cấp hoặc xác thực tên chủ tài khoản.")

    config_value = {
        "bankCode": bank_code,
        "bankShortName": bank_short_name,
        "bankFullName": bank_full_name,
        "accountNumber": account_number,
        "accountOwner": account_owner,
        "updatedAt": datetime.now(timezone.utc).isoformat(),
        "updatedBy": str(admin_user.get("_id", "admin"))
    }

    await admin_bank_config_collection.update_one(
        {"key": "admin_bank_config"},
        {"$set": {"key": "admin_bank_config", "value": config_value}},
        upsert=True
    )

    return {
        "success": True,
        "message": "Cấu hình tài khoản ngân hàng nhận tiền Subscription thành công!",
        "data": config_value
    }



