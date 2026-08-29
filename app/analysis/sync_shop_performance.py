from fastapi import APIRouter, BackgroundTasks, Depends
from app.core.database import orders_collection, shop_dashboards_collection, shop_charts_collection, market_prices_collection, redis_client, transactions_collection
from app.core.utils import get_seller_id
from datetime import datetime, timedelta, timezone
import json

router = APIRouter()

@router.get("/analysis/shop-performance")
async def get_shop_performance(seller_id: str = Depends(get_seller_id)):
    cache_key = f"shop_performance:{seller_id}"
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
                        print(f"Redis: Lấy hiệu suất cửa hàng từ cache cho Shop {seller_id}")
                        return data
                except Exception:
                    pass
    except Exception as e:
        print(f"Redis: Lỗi đọc cache shop_performance: {e}")

    doc = await shop_dashboards_collection.find_one({"_id": seller_id})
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
            print(f"[Shop Dashboard] Phat hien qua ngay moi (DB date != today). Kich hoat dong bo lai cho shop {seller_id}")
            await sync_shop_overall_performance(seller_id)
            doc = await shop_dashboards_collection.find_one({"_id": seller_id})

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
            "growth_volume_365d_percent": 0.0,
            "store_price_vs_market_percent": 0.0
        }
        return default_data
    
    doc["id"] = str(doc["_id"])
    doc.pop("_id", None)
    if isinstance(doc.get("updated_at"), datetime):
        doc["updated_at"] = doc["updated_at"].isoformat()

    try:
        await redis_client.set(cache_key, json.dumps(doc), ex=3600)
        print(f"Redis: Đã ghi cache shop_performance cho Shop {seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi ghi cache shop_performance: {e}")

    return doc

# Endpoint biểu đồ doanh thu
@router.get("/analysis/revenue-chart")
async def get_revenue_chart(filter: str = "30 ngày", seller_id: str = Depends(get_seller_id)):
    cache_key = f"revenue_chart:{seller_id}:{filter}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy revenue-chart từ cache: {filter}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis error: {e}")

    doc = await shop_charts_collection.find_one({"_id": seller_id})
    if not doc or "revenue_charts" not in doc:
        results = []
    else:
        results = doc["revenue_charts"].get(filter, [])

    try:
        await redis_client.set(cache_key, json.dumps(results), ex=300)
    except Exception as e:
        print(f"Redis error: {e}")

    return results

# Endpoint biểu đồ tồn kho
@router.get("/analysis/inventory-chart")
async def get_inventory_chart(filter: str = "30 ngày", seller_id: str = Depends(get_seller_id)):
    cache_key = f"inventory_chart:{seller_id}:{filter}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy inventory-chart từ cache: {filter}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis error: {e}")

    doc = await shop_charts_collection.find_one({"_id": seller_id})
    if not doc or "inventory_charts" not in doc:
        response_data = {"import": [], "export": []}
    else:
        response_data = doc["inventory_charts"].get(filter, {"import": [], "export": []})

    try:
        await redis_client.set(cache_key, json.dumps(response_data), ex=300)
    except Exception as e:
        print(f"Redis error: {e}")

    return response_data

# Endpoint biểu đồ xếp hạng sản phẩm 
@router.get("/analysis/product-ranking")
async def get_product_ranking(filter: str = "30 ngày", seller_id: str = Depends(get_seller_id)):
    cache_key = f"product_ranking:{seller_id}:{filter}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy product-ranking từ cache: {filter}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis error: {e}")

    doc = await shop_charts_collection.find_one({"_id": seller_id})
    if not doc or "product_rankings" not in doc:
        results = []
    else:
        results = doc["product_rankings"].get(filter, [])

    try:
        await redis_client.set(cache_key, json.dumps(results), ex=300)
    except Exception as e:
        print(f"Redis error: {e}")

# Endpoint lấy toàn bộ dữ liệu biểu đồ phân tích
@router.get("/analysis/shop-charts")
async def get_shop_charts(seller_id: str = Depends(get_seller_id)):
    cache_key = f"shop_charts_all:{seller_id}"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print(f"Redis: Lấy shop-charts từ cache cho Shop {seller_id}")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis error: {e}")

    doc = await shop_charts_collection.find_one({"_id": seller_id})
    if not doc:
        response_data = {
            "revenue_charts": {},
            "inventory_charts": {},
            "product_rankings": {}
        }
    else:
        response_data = {
            "revenue_charts": doc.get("revenue_charts", {}),
            "inventory_charts": doc.get("inventory_charts", {}),
            "product_rankings": doc.get("product_rankings", {})
        }

    try:
        await redis_client.set(cache_key, json.dumps(response_data), ex=300)
    except Exception as e:
        print(f"Redis error: {e}")

    return response_data

# Endpoint năng xuất cửa hàng 
@router.post("/analysis/sync-shop-performance")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(sync_shop_overall_performance)
    return {"message": "Đồng bộ hiệu suất cửa hàng bắt đầu chạy"}

async def sync_shop_overall_performance(seller_id: str = None, order_amount: float = 0, order_qty: int = 0):
    try:
        tz = timezone(timedelta(hours=7))
        now_local = datetime.now(tz)
        today_local = now_local.date()

        if seller_id and (order_amount > 0 or order_qty > 0):
            # Lấy bản ghi hiện tại từ shop_dashboards_collection
            doc = await shop_dashboards_collection.find_one({"_id": seller_id})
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

                    await shop_dashboards_collection.update_one({"_id": seller_id}, {"$set": update_set})
                    
                    try:
                        await redis_client.delete(f"shop_performance:{seller_id}")
                        await redis_client.delete(f"shop_charts_all:{seller_id}")
                        for filt in ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"]:
                            await redis_client.delete(f"revenue_chart:{seller_id}:{filt}")
                            await redis_client.delete(f"inventory_chart:{seller_id}:{filt}")
                            await redis_client.delete(f"product_ranking:{seller_id}:{filt}")
                        print(f"Redis: Đã xóa cache shop_performance và charts cho Shop {seller_id}")
                    except Exception as cache_err:
                        print(f"Redis: Lỗi xóa cache shop_performance: {cache_err}")
                    return
        # Lấy giá thị trường hiện tại từ MongoDB
        print("Đang đọc dữ liệu giá thị trường từ MongoDB...")
        market_prices = {}
        try:
            cursor_m = market_prices_collection.find()
            async for doc_m in cursor_m:
                orig_q = doc_m.get("original_query")
                price_val = doc_m.get("price")
                if orig_q and price_val is not None:
                    market_prices[orig_q] = price_val
            print(f"Lấy thành công {len(market_prices)} sản phẩm từ MongoDB.")
        except Exception as db_err:
            print(f"Lỗi khi đọc giá thị trường từ MongoDB (sẽ mặc định không so sánh giá): {str(db_err)}")

        # Lấy đơn hàng hoàn thành từ MongoDB
        print("Đang đọc đơn hàng từ MongoDB...")
        query_filter = {"status": "completed"}
        if seller_id:
            query_filter["sellerId"] = seller_id
            print(f"Lọc đơn hàng theo sellerId: {seller_id}")
            
        cursor = orders_collection.find(query_filter)
        orders = await cursor.to_list(length=100000)
        print(f"Tìm thấy {len(orders)} đơn hàng hoàn thành trên MongoDB.")

        # Gom nhóm đơn hàng theo sellerId
        orders_by_seller = {}
        for doc in orders:
            seller_id_key = doc.get("sellerId")
            if not seller_id_key:
                continue
            if seller_id_key not in orders_by_seller:
                orders_by_seller[seller_id_key] = []
            orders_by_seller[seller_id_key].append(doc)

        if seller_id and seller_id not in orders_by_seller:
            orders_by_seller[seller_id] = []

        # Múi giờ Việt Nam GMT+7 để đối chiếu chính xác ngày bán hàng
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
            
            actual_shop_revenue = 0
            equivalent_market_value = 0

            for data in seller_orders:
                created_at_utc = data.get("createdAt")
                if not created_at_utc:
                    continue
                
                # Chuyển đổi timestamp sang múi giờ Việt Nam
                # Đảm bảo đối tượng datetime có thông tin múi giờ trước khi convert
                if created_at_utc.tzinfo is None:
                    created_at_utc = created_at_utc.replace(tzinfo=timezone.utc)
                created_at_local = created_at_utc.astimezone(tz)
                order_date = created_at_local.date()
                
                amount = data.get("totalAmount", 0)
                items = data.get("items", [])
                total_qty = sum(item.get("quantity", 0) for item in items)
                
                # Doanh thu & sản lượng hôm nay
                if order_date == today_local:
                    rev_1d_curr += amount
                    qty_1d_curr += total_qty
                # Hôm qua
                elif order_date == today_local - timedelta(days=1):
                    rev_1d_prev += amount
                    qty_1d_prev += total_qty
                    
                # Tuần này (7 ngày gần nhất)
                if today_local - timedelta(days=6) <= order_date <= today_local:
                    rev_7d_curr += amount
                    qty_7d_curr += total_qty
                    for item in items:
                        qty = item.get("quantity", 0)
                        price = item.get("price", 0)
                        prod_name = item.get("productName", "")
                        actual_shop_revenue += price * qty
                        if prod_name in market_prices:
                            equivalent_market_value += market_prices[prod_name] * qty
                # Tuần trước (7 ngày trước đó nữa)
                elif today_local - timedelta(days=13) <= order_date <= today_local - timedelta(days=7):
                    rev_7d_prev += amount
                    qty_7d_prev += total_qty
                    
                # Tháng này (30 ngày gần nhất)
                if today_local - timedelta(days=29) <= order_date <= today_local:
                    rev_30d_curr += amount
                    qty_30d_curr += total_qty
                # Tháng trước (30 ngày trước đó nữa)
                elif today_local - timedelta(days=59) <= order_date <= today_local - timedelta(days=30):
                    rev_30d_prev += amount
                    qty_30d_prev += total_qty
                    
                # Năm nay
                if order_date.year == today_local.year:
                    rev_365d_curr += amount
                    qty_365d_curr += total_qty
                # Năm ngoái
                elif order_date.year == today_local.year - 1:
                    rev_365d_prev += amount
                    qty_365d_prev += total_qty

            # Hàm tính tỷ lệ % tăng trưởng giữa 2 kỳ
            def calc_growth(curr, prev):
                if prev == 0 and curr == 0:
                    return 0.0
                if prev == 0 and curr > 0:
                    return 100.0
                return round(((curr - prev) / prev) * 100, 2)

            store_price_vs_market = 0.0
            if equivalent_market_value > 0:
                store_price_vs_market = round(((actual_shop_revenue - equivalent_market_value) / equivalent_market_value) * 100, 2)

            # Lọc và gom nhóm dữ liệu biểu đồ phân tích trực tiếp dưới Database
            revenue_charts = {}
            inventory_charts = {}
            product_rankings = {}
            
            for filt in ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"]:
                # 1. Biểu đồ doanh thu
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
                else:  # "30 ngày"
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
                cursor_rev = orders_collection.aggregate(pipeline_rev)
                revenue_charts[filt] = await cursor_rev.to_list(length=1000)

                # 2. Biểu đồ Nhập xuất kho
                match_query_inv = {"userId": s_id}
                if filt == "Hôm nay":
                    start_date_inv = datetime(now_local.year, now_local.month, now_local.day, tzinfo=tz)
                    group_format_inv = "%H:00"
                elif filt == "7 ngày":
                    start_date_inv = datetime(now_local.year, now_local.month, now_local.day, tzinfo=tz) - timedelta(days=6)
                    group_format_inv = "%d/%m"
                elif filt == "Năm nay":
                    start_date_inv = datetime(now_local.year, 1, 1, tzinfo=tz)
                    group_format_inv = "Tháng %m"
                else:  # "30 ngày"
                    start_date_inv = datetime(now_local.year, now_local.month, now_local.day, tzinfo=tz) - timedelta(days=29)
                    group_format_inv = "%d/%m"
                    
                match_query_inv["timestamp"] = {"$gte": start_date_inv}
                pipeline_inv = [
                    {"$match": match_query_inv},
                    {
                        "$group": {
                            "_id": {
                                "label": {
                                    "$dateToString": {
                                        "format": group_format_inv,
                                        "date": "$timestamp",
                                        "timezone": "+07:00"
                                    }
                                },
                                "type": "$type"
                            },
                            "totalValue": {"$sum": "$totalValue"}
                        }
                    },
                    {
                        "$project": {
                            "label": "$_id.label",
                            "type": "$_id.type",
                            "value": "$totalValue",
                            "_id": 0
                        }
                    },
                    {"$sort": {"label": 1}}
                ]
                cursor_inv = transactions_collection.aggregate(pipeline_inv)
                results_inv = await cursor_inv.to_list(length=1000)
                import_list = []
                export_list = []
                for item in results_inv:
                    t_type = item.get("type", "import")
                    chart_item = {"label": item.get("label"), "value": item.get("value", 0.0)}
                    if t_type == "import":
                        import_list.append(chart_item)
                    else:
                        export_list.append(chart_item)
                inventory_charts[filt] = {
                    "import": import_list,
                    "export": export_list
                }

                # 3. Bảng xếp hạng sản phẩm bán chạy nhất
                pipeline_rank = [
                    {"$match": match_query},
                    {"$unwind": "$items"},
                    {
                        "$group": {
                            "_id": "$items.productId",
                            "productName": {"$first": "$items.productName"},
                            "totalQty": {"$sum": "$items.quantity"},
                            "totalRevenue": {"$sum": {"$multiply": ["$items.quantity", "$items.price"]}}
                        }
                    },
                    {
                        "$project": {
                            "productId": "$_id",
                            "productName": 1,
                            "totalQty": 1,
                            "totalRevenue": 1,
                            "_id": 0
                        }
                    },
                    {"$sort": {"totalRevenue": -1}},
                    {"$limit": 10}
                ]
                cursor_rank = orders_collection.aggregate(pipeline_rank)
                product_rankings[filt] = await cursor_rank.to_list(length=100)

            doc_data = {
                "shop_id": s_id,
                
                # Doanh thu thực tế
                "doanh_thu_hom_nay": int(rev_1d_curr),
                "doanh_thu_tuan_nay": int(rev_7d_curr),
                "doanh_thu_thang_nay": int(rev_30d_curr),
                "doanh_thu_nam_nay": int(rev_365d_curr),
                
                # Sản lượng thực tế
                "san_luong_hom_nay": int(qty_1d_curr),
                "san_luong_tuan_nay": int(qty_7d_curr),
                "san_luong_thang_nay": int(qty_30d_curr),
                "san_luong_nam_nay": int(qty_365d_curr),
                
                # Tỷ lệ % tăng trưởng doanh thu
                "growth_revenue_1d_percent": float(calc_growth(rev_1d_curr, rev_1d_prev)),
                "growth_revenue_7d_percent": float(calc_growth(rev_7d_curr, rev_7d_prev)),
                "growth_revenue_30d_percent": float(calc_growth(rev_30d_curr, rev_30d_prev)),
                "growth_revenue_365d_percent": float(calc_growth(rev_365d_curr, rev_365d_prev)),

                # Tỷ lệ % tăng trưởng sản lượng
                "growth_volume_1d_percent": float(calc_growth(qty_1d_curr, qty_1d_prev)),
                "growth_volume_7d_percent": float(calc_growth(qty_7d_curr, qty_7d_prev)),
                "growth_volume_30d_percent": float(calc_growth(qty_30d_curr, qty_30d_prev)),
                "growth_volume_365d_percent": float(calc_growth(qty_365d_curr, qty_365d_prev)),
                
                # Chỉ số giá so với thị trường
                "store_price_vs_market_percent": float(store_price_vs_market),
                "updated_at": datetime.now(timezone.utc)
            }

            charts_data = {
                "shop_id": s_id,
                "revenue_charts": revenue_charts,
                "inventory_charts": inventory_charts,
                "product_rankings": product_rankings,
                "updated_at": datetime.now(timezone.utc)
            }

            # Lưu vào MongoDB collection shop_dashboards
            await shop_dashboards_collection.update_one(
                {"_id": s_id},
                {"$set": doc_data},
                upsert=True
            )

            # Lưu vào MongoDB collection shop_charts
            await shop_charts_collection.update_one(
                {"_id": s_id},
                {"$set": charts_data},
                upsert=True
            )
            
            # Xóa cache Redis của shop tương ứng
            try:
                await redis_client.delete(f"shop_performance:{s_id}")
                await redis_client.delete(f"shop_charts_all:{s_id}")
                for filt in ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"]:
                    await redis_client.delete(f"revenue_chart:{s_id}:{filt}")
                    await redis_client.delete(f"inventory_chart:{s_id}:{filt}")
                    await redis_client.delete(f"product_ranking:{s_id}:{filt}")
                print(f"Redis: Đã xóa cache shop_performance và charts cho Shop {s_id}")
            except Exception as cache_err:
                print(f"Redis: Lỗi xóa cache shop_performance: {cache_err}")
                
            total_synced += 1

        print(f"Đã cập nhật thành công dữ liệu {total_synced} shop từ MongoDB lên shop_dashboards!")

    except Exception as e:
        print(f"Xảy ra lỗi trong quá trình đồng bộ: {str(e)}")
        raise e