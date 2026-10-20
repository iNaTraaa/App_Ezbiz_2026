from datetime import datetime
from fastapi import APIRouter
from app.core.database import subscription_plans_collection

router = APIRouter(prefix="/api/subscriptions", tags=["Gói Dịch Vụ "])

@router.get("/plans")
async def get_public_subscription_plans():
    cursor = subscription_plans_collection.find({"isActive": True}).sort("order", 1)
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

