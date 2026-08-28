from fastapi import APIRouter, Depends, HTTPException
from app.core.database import shop_dashboards_collection, fnb_dashboards, predict_tax_collection
from app.core.utils import get_seller_id
from datetime import datetime, timezone

router = APIRouter(prefix="/api/predict-tax")

@router.get("")
async def get_and_predict_tax(seller_id: str = Depends(get_seller_id)):
    try:
        # Lấy dữ liệu từ shop_dashboards
        shop_doc = await shop_dashboards_collection.find_one({"_id": seller_id})
        shop_revenue = shop_doc.get("doanh_thu_nam_nay", 0) if shop_doc else 0

        # Lấy dữ liệu từ fnb_dashboards
        fnb_doc = await fnb_dashboards.find_one({"_id": seller_id})
        fnb_revenue = fnb_doc.get("doanh_thu_nam_nay", 0) if fnb_doc else 0

        # Tính tổng doanh thu năm nay
        total_revenue_year = shop_revenue + fnb_revenue

        # Lưu/Cập nhật vào collection preidictTax
        doc_data = {
            "shop_id": seller_id,
            "doanh_thu_shop_nam_nay": int(shop_revenue),
            "doanh_thu_fnb_nam_nay": int(fnb_revenue),
            "tong_doanh_thu_nam_nay": int(total_revenue_year),
            "updated_at": datetime.now(timezone.utc)
        }
        
        await predict_tax_collection.update_one(
            {"_id": seller_id},
            {"$set": doc_data},
            upsert=True
        )

        return {
            "status": "success",
            "data": {
                "shop_id": seller_id,
                "doanh_thu_shop_nam_nay": int(shop_revenue),
                "doanh_thu_fnb_nam_nay": int(fnb_revenue),
                "tong_doanh_thu_nam_nay": int(total_revenue_year),
                "updated_at": doc_data["updated_at"].isoformat()
            }
        }
        
    except Exception as e:
        print(f"Lỗi khi tổng hợp doanh thu và dự đoán thuế: {str(e)}")
        raise HTTPException(status_code=500, detail=f"Lỗi máy chủ khi tổng hợp doanh thu dự báo: {str(e)}")

