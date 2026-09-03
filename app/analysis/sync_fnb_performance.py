from fastapi import APIRouter, BackgroundTasks, Depends
from app.core.database import (
    fnb_orders_collection,
    fnb_dashboards,
    fnb_charts,
    food_items_collection,
    redis_client,
)
from app.core.utils import get_seller_id
from datetime import datetime, timedelta, timezone
import json

router = APIRouter(prefix="/api/fnb/analysis")

async def invalidate_fnb_analysis_cache(seller_id: str):
    try:
        await redis_client.delete(f"fnb_performance:{seller_id}")
        await redis_client.delete(f"fnb_charts_all:{seller_id}")
        for filt in ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"]:
            await redis_client.delete(f"fnb_revenue_chart:{seller_id}:{filt}")
            await redis_client.delete(f"fnb_food_ranking:{seller_id}:{filt}")
        print(f"Redis: Đã xoá cache F&B performance và charts cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi xoá cache F&B performance: {e}")

@router.get("/performance")
async def get_fnb_performance(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_performance:{seller_id}"
    tz = timezone(timedelta(hours=7))
    today_local = datetime.now(tz).date()

    try:
        cached = await redis_client.get(cache_key)
        if cached:
            data = json.loads(cached)
            updated_at_str = data.get("updated_at")
            if updated_at_str:
                try:
                    dt = datetime.fromisoformat(updated_at_str)
                    if dt.tzinfo is None:
                        dt = dt.replace(tzinfo=timezone.utc)
                    cache_date_local = dt.astimezone(tz).date()
                    if cache_date_local == today_local:
                        print(f"Redis: Lấy hiệu suất F&B từ cache cho Shop {seller_id}")
                        return data
                except Exception:
                    pass
    except Exception as e:
        print(f"Redis: Lỗi đọc cache fnb_performance: {e}")

    doc = await fnb_dashboards.find_one({"_id": seller_id})
    if doc:
        # Kiểm tra xem tài liệu trong DB có phải từ ngày cũ không
        updated_at = doc.get("updated_at")
        is_same_day = False
        if isinstance(updated_at, datetime):
            if updated_at.tzinfo is None:
                updated_at = updated_at.replace(tzinfo=timezone.utc)
            is_same_day = (updated_at.astimezone(tz).date() == today_local)
        
        # Nếu đã sang ngày mới mà chưa có đơn mới (DB date != today), bắt buộc chạy đồng bộ lại để reset doanh thu về 0
        if not is_same_day:
            print(f"[F&B Dashboard] Phat hien qua ngay moi (DB date != today). Kich hoat dong bo lai cho shop {seller_id}")
            await sync_fnb_overall_performance(seller_id)
            doc = await fnb_dashboards.find_one({"_id": seller_id})
            
    if not doc:
        default_data = {
            "shop_id": seller_id,
            "doanh_thu_hom_nay": 0,
            "doanh_thu_tuan_nay": 0,
            "doanh_thu_thang_nay": 0,
            "doanh_thu_nam_nay": 0,
            "san_luong_hom_nay": 0,
            "san_luong_tuan_nay": 0,
            "san_luong_thang_nay": 0,
            "san_luong_nam_nay": 0,
            "growth_revenue_1d_percent": 0.0,
            "growth_revenue_7d_percent": 0.0,
            "growth_revenue_30d_percent": 0.0,
            "growth_revenue_365d_percent": 0.0,
            "growth_volume_1d_percent": 0.0,
            "growth_volume_7d_percent": 0.0,
            "growth_volume_30d_percent": 0.0,
            "growth_volume_365d_percent": 0.0
        }
        return default_data
    
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    if isinstance(doc.get("updated_at"), datetime):
        doc["updated_at"] = doc["updated_at"].isoformat()

    try:
        await redis_client.set(cache_key, json.dumps(doc), ex=3600)
        print(f"Redis: Đã ghi cache fnb_performance cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi ghi cache fnb_performance: {e}")

    return doc

@router.get("/revenue-chart")
async def get_fnb_revenue_chart(filter: str = "30 ngày", seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_revenue_chart:{seller_id}:{filter}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy fnb-revenue-chart từ cache: {filter}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis error: {e}")

    doc = await fnb_charts.find_one({"_id": seller_id})
    if not doc or "revenue_charts" not in doc:
        results = []
    else:
        results = doc["revenue_charts"].get(filter, [])

    try:
        await redis_client.set(cache_key, json.dumps(results), ex=300)
    except Exception as e:
        print(f"Redis error: {e}")

    return results

@router.get("/food-ranking")
async def get_fnb_food_ranking(filter: str = "30 ngày", seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_food_ranking:{seller_id}:{filter}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy fnb-food-ranking từ cache: {filter}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis error: {e}")

    doc = await fnb_charts.find_one({"_id": seller_id})
    if not doc or "food_rankings" not in doc:
        results = []
    else:
        results = doc["food_rankings"].get(filter, [])

    try:
        await redis_client.set(cache_key, json.dumps(results), ex=300)
    except Exception as e:
        print(f"Redis error: {e}")

    return results

@router.get("/charts")
async def get_fnb_charts(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_charts_all:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy fnb-charts từ cache cho Shop {seller_id}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis error: {e}")

    doc = await fnb_charts.find_one({"_id": seller_id})
    if not doc:
        response_data = {
            "revenue_charts": {},
            "food_rankings": {}
        }
    else:
        response_data = {
            "revenue_charts": doc.get("revenue_charts", {}),
            "food_rankings": doc.get("food_rankings", {})
        }

    try:
        await redis_client.set(cache_key, json.dumps(response_data), ex=300)
        print(f"Redis: Đã ghi cache fnb-charts-all cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis error: {e}")

    return response_data

@router.post("/sync")
async def trigger_fnb_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(sync_fnb_overall_performance)
    return {"message": "Đồng bộ hiệu suất F&B bắt đầu chạy"}

async def sync_fnb_overall_performance(seller_id: str = None, order_amount: float = 0, order_qty: int = 0):
    try:
        tz = timezone(timedelta(hours=7))
        now_local = datetime.now(tz)
        today_local = now_local.date()

        if seller_id and (order_amount > 0 or order_qty > 0):
            # Lấy bản ghi hiện tại
            doc = await fnb_dashboards.find_one({"_id": seller_id})
            if doc:
                updated_at = doc.get("updated_at")
                is_same_day = False
                if isinstance(updated_at, datetime):
                    if updated_at.tzinfo is None:
                        updated_at = updated_at.replace(tzinfo=timezone.utc)
                    is_same_day = (updated_at.astimezone(tz).date() == today_local)

                if is_same_day:
                    # Cộng lũy tiến
                    new_rev_1d = doc.get("doanh_thu_hom_nay", 0) + order_amount
                    new_rev_7d = doc.get("doanh_thu_tuan_nay", 0) + order_amount
                    new_rev_30d = doc.get("doanh_thu_thang_nay", 0) + order_amount
                    new_rev_365d = doc.get("doanh_thu_nam_nay", 0) + order_amount

                    new_qty_1d = doc.get("san_luong_hom_nay", 0) + order_qty
                    new_qty_7d = doc.get("san_luong_tuan_nay", 0) + order_qty
                    new_qty_30d = doc.get("san_luong_thang_nay", 0) + order_qty
                    new_qty_365d = doc.get("san_luong_nam_nay", 0) + order_qty

                    # Công thức tính ngược doanh thu kỳ trước để tính tỷ lệ tăng trưởng mới
                    def get_prev_val(curr, growth_pct):
                        if growth_pct == 100.0 or growth_pct is None:
                            return 0
                        try:
                            return curr / (1 + (growth_pct / 100.0))
                        except Exception:
                            return 0

                    rev_1d_prev = get_prev_val(doc.get("doanh_thu_hom_nay", 0), doc.get("growth_revenue_1d_percent", 100.0))
                    rev_7d_prev = get_prev_val(doc.get("doanh_thu_tuan_nay", 0), doc.get("growth_revenue_7d_percent", 100.0))
                    rev_30d_prev = get_prev_val(doc.get("doanh_thu_thang_nay", 0), doc.get("growth_revenue_30d_percent", 100.0))
                    rev_365d_prev = get_prev_val(doc.get("doanh_thu_nam_nay", 0), doc.get("growth_revenue_365d_percent", 100.0))

                    qty_1d_prev = get_prev_val(doc.get("san_luong_hom_nay", 0), doc.get("growth_volume_1d_percent", 100.0))
                    qty_7d_prev = get_prev_val(doc.get("san_luong_tuan_nay", 0), doc.get("growth_volume_7d_percent", 100.0))
                    qty_30d_prev = get_prev_val(doc.get("san_luong_thang_nay", 0), doc.get("growth_volume_30d_percent", 100.0))
                    qty_365d_prev = get_prev_val(doc.get("san_luong_nam_nay", 0), doc.get("growth_volume_365d_percent", 100.0))

                    def calc_growth(curr, prev):
                        if prev == 0 and curr == 0:
                            return 0.0
                        if prev == 0:
                            return 100.0
                        return round(((curr - prev) / prev) * 100, 2)

                    update_set = {
                        "doanh_thu_hom_nay": int(new_rev_1d),
                        "doanh_thu_tuan_nay": int(new_rev_7d),
                        "doanh_thu_thang_nay": int(new_rev_30d),
                        "doanh_thu_nam_nay": int(new_rev_365d),
                        "san_luong_hom_nay": int(new_qty_1d),
                        "san_luong_tuan_nay": int(new_qty_7d),
                        "san_luong_thang_nay": int(new_qty_30d),
                        "san_luong_nam_nay": int(new_qty_365d),
                        "growth_revenue_1d_percent": float(calc_growth(new_rev_1d, rev_1d_prev)),
                        "growth_revenue_7d_percent": float(calc_growth(new_rev_7d, rev_7d_prev)),
                        "growth_revenue_30d_percent": float(calc_growth(new_rev_30d, rev_30d_prev)),
                        "growth_revenue_365d_percent": float(calc_growth(new_rev_365d, rev_365d_prev)),
                        "growth_volume_1d_percent": float(calc_growth(new_qty_1d, qty_1d_prev)),
                        "growth_volume_7d_percent": float(calc_growth(new_qty_7d, qty_7d_prev)),
                        "growth_volume_30d_percent": float(calc_growth(new_qty_30d, qty_30d_prev)),
                        "growth_volume_365d_percent": float(calc_growth(new_qty_365d, qty_365d_prev)),
                        "updated_at": datetime.now(timezone.utc)
                    }

                    await fnb_dashboards.update_one({"_id": seller_id}, {"$set": update_set})
                    
                    try:
                        await redis_client.delete(f"fnb_performance:{seller_id}")
                        await redis_client.delete(f"fnb_charts_all:{seller_id}")
                        for filt in ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"]:
                            await redis_client.delete(f"fnb_revenue_chart:{seller_id}:{filt}")
                            await redis_client.delete(f"fnb_food_ranking:{seller_id}:{filt}")
                        print(f"Redis: Đã xóa cache fnb_performance và charts cho Shop {seller_id}")
                    except Exception as cache_err:
                        print(f"Redis: Lỗi xóa cache fnb_performance: {cache_err}")
                    return

        print("Đang đọc đơn hàng F&B hoàn thành từ MongoDB...")
        query_filter = {"status": "completed"}
        if seller_id:
            query_filter["sellerId"] = seller_id
            print(f"Lọc đơn F&B theo sellerId: {seller_id}")
            
        cursor = fnb_orders_collection.find(query_filter)
        orders = await cursor.to_list(length=100000)
        print(f"Tìm thấy {len(orders)} đơn F&B hoàn thành.")

        orders_by_seller = {}
        for doc in orders:
            s_id_key = doc.get("sellerId")
            if not s_id_key:
                continue
            if s_id_key not in orders_by_seller:
                orders_by_seller[s_id_key] = []
            orders_by_seller[s_id_key].append(doc)

        if seller_id and seller_id not in orders_by_seller:
            orders_by_seller[seller_id] = []

        tz = timezone(timedelta(hours=7))
        now_local = datetime.now(tz)
        today_local = now_local.date()

        total_synced = 0

        for s_id, seller_orders in orders_by_seller.items():
            rev_1d_curr = 0
            rev_1d_prev = 0
            rev_7d_curr = 0
            rev_7d_prev = 0
            rev_30d_curr = 0
            rev_30d_prev = 0
            rev_365d_curr = 0
            rev_365d_prev = 0
            
            qty_1d_curr = 0
            qty_1d_prev = 0
            qty_7d_curr = 0
            qty_7d_prev = 0
            qty_30d_curr = 0
            qty_30d_prev = 0
            qty_365d_curr = 0
            qty_365d_prev = 0

            for data in seller_orders:
                created_at_utc = data.get("createdAt")
                if not created_at_utc:
                    continue
                
                if created_at_utc.tzinfo is None:
                    created_at_utc = created_at_utc.replace(tzinfo=timezone.utc)
                created_at_local = created_at_utc.astimezone(tz)
                order_date = created_at_local.date()
                
                amount = data.get("totalAmount", 0)
                items = data.get("items", [])
                total_qty = sum(item.get("quantity", 0) for item in items)
                
                if order_date == today_local:
                    rev_1d_curr += amount
                    qty_1d_curr += total_qty
                elif order_date == today_local - timedelta(days=1):
                    rev_1d_prev += amount
                    qty_1d_prev += total_qty
                    
                if today_local - timedelta(days=6) <= order_date <= today_local:
                    rev_7d_curr += amount
                    qty_7d_curr += total_qty
                elif today_local - timedelta(days=13) <= order_date <= today_local - timedelta(days=7):
                    rev_7d_prev += amount
                    qty_7d_prev += total_qty
                    
                if today_local - timedelta(days=29) <= order_date <= today_local:
                    rev_30d_curr += amount
                    qty_30d_curr += total_qty
                elif today_local - timedelta(days=59) <= order_date <= today_local - timedelta(days=30):
                    rev_30d_prev += amount
                    qty_30d_prev += total_qty
                    
                if order_date.year == today_local.year:
                    rev_365d_curr += amount
                    qty_365d_curr += total_qty
                elif order_date.year == today_local.year - 1:
                    rev_365d_prev += amount
                    qty_365d_prev += total_qty

            def calc_growth(curr, prev):
                if prev == 0 and curr == 0:
                    return 0.0
                if prev == 0 and curr > 0:
                    return 100.0
                return round(((curr - prev) / prev) * 100, 2)

            revenue_charts = {}
            food_rankings = {}
            
            # Lấy danh sách món ăn hiện tại của shop để map tên món mới nhất
            food_docs = await food_items_collection.find({"sellerId": s_id}).to_list(1000)
            food_name_map = {str(doc["_id"]): doc.get("name", "").strip() for doc in food_docs if doc.get("name")}

            for filt in ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"]:
                match_query = {"sellerId": s_id, "status": "completed"}
                if filt == "Hôm nay":
                    start_date_rev = datetime(now_local.year, now_local.month, now_local.day, tzinfo=tz)
                    group_format = "%H:00"
                elif filt == "7 ngày":
                    start_date_rev = datetime(now_local.year, now_local.month, now_local.day, tzinfo=tz) - timedelta(days=6)
                    group_format = "%d/%m"
                elif filt == "Năm nay":
                    start_date_rev = datetime(now_local.year, 1, 1, tzinfo=tz)
                    group_format = "Tháng %m"
                else: # "30 ngày"
                    start_date_rev = datetime(now_local.year, now_local.month, now_local.day, tzinfo=tz) - timedelta(days=29)
                    group_format = "%d/%m"
                
                match_query["createdAt"] = {"$gte": start_date_rev}
                pipeline_rev = [
                    {"$match": match_query},
                    {
                        "$group": {
                            "_id": {
                                "$dateToString": {
                                    "format": group_format,
                                    "date": "$createdAt",
                                    "timezone": "+07:00"
                                }
                            },
                            "revenue": {"$sum": "$totalAmount"}
                        }
                    },
                    {"$project": {"label": "$_id", "value": "$revenue", "_id": 0}},
                    {"$sort": {"label": 1}}
                ]
                cursor_rev = fnb_orders_collection.aggregate(pipeline_rev)
                revenue_charts[filt] = await cursor_rev.to_list(length=1000)

                pipeline_rank = [
                    {"$match": match_query},
                    {"$unwind": "$items"},
                    {
                        "$group": {
                            "_id": "$items.foodItemId",
                            "foodItemName": {"$first": "$items.foodItemName"},
                            "totalQty": {"$sum": "$items.quantity"},
                            "totalRevenue": {"$sum": {"$multiply": ["$items.quantity", "$items.price"]}}
                        }
                    },
                    {
                        "$project": {
                            "foodItemId": "$_id",
                            "foodItemName": 1,
                            "totalQty": 1,
                            "totalRevenue": 1,
                            "_id": 0
                        }
                    },
                    {"$sort": {"totalRevenue": -1}},
                    {"$limit": 10}
                ]
                cursor_rank = fnb_orders_collection.aggregate(pipeline_rank)
                rank_items = await cursor_rank.to_list(length=100)

                # Ghi đè tên món mới nhất nếu món đó tồn tại trong danh mục món của shop
                for r in rank_items:
                    f_id = str(r.get("foodItemId", ""))
                    if f_id in food_name_map:
                        r["foodItemName"] = food_name_map[f_id]

                food_rankings[filt] = rank_items

            doc_data = {
                "shop_id": s_id,
                "doanh_thu_hom_nay": int(rev_1d_curr),
                "doanh_thu_tuan_nay": int(rev_7d_curr),
                "doanh_thu_thang_nay": int(rev_30d_curr),
                "doanh_thu_nam_nay": int(rev_365d_curr),
                "san_luong_hom_nay": int(qty_1d_curr),
                "san_luong_tuan_nay": int(qty_7d_curr),
                "san_luong_thang_nay": int(qty_30d_curr),
                "san_luong_nam_nay": int(qty_365d_curr),
                "growth_revenue_1d_percent": float(calc_growth(rev_1d_curr, rev_1d_prev)),
                "growth_revenue_7d_percent": float(calc_growth(rev_7d_curr, rev_7d_prev)),
                "growth_revenue_30d_percent": float(calc_growth(rev_30d_curr, rev_30d_prev)),
                "growth_revenue_365d_percent": float(calc_growth(rev_365d_curr, rev_365d_prev)),
                "growth_volume_1d_percent": float(calc_growth(qty_1d_curr, qty_1d_prev)),
                "growth_volume_7d_percent": float(calc_growth(qty_7d_curr, qty_7d_prev)),
                "growth_volume_30d_percent": float(calc_growth(qty_30d_curr, qty_30d_prev)),
                "growth_volume_365d_percent": float(calc_growth(qty_365d_curr, qty_365d_prev)),
                "updated_at": datetime.now(timezone.utc)
            }

            charts_data = {
                "shop_id": s_id,
                "revenue_charts": revenue_charts,
                "food_rankings": food_rankings,
                "updated_at": datetime.now(timezone.utc)
            }

            await fnb_dashboards.update_one(
                {"_id": s_id},
                {"$set": doc_data},
                upsert=True
            )

            await fnb_charts.update_one(
                {"_id": s_id},
                {"$set": charts_data},
                upsert=True
            )
            
            await invalidate_fnb_analysis_cache(s_id)
            total_synced += 1

        print(f"Đã cập nhật thành công báo cáo F&B cho {total_synced} shop!")

    except Exception as e:
        print(f"Lỗi khi đồng bộ báo cáo F&B: {str(e)}")
        raise e
