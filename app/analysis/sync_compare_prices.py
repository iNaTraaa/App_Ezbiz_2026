from google.cloud import bigquery
from fastapi import APIRouter, BackgroundTasks, Depends
from app.core.database import orders_collection, product_compare_prices_collection, redis_client
from app.core.utils import get_seller_id
from datetime import datetime, timedelta, timezone
import json

router = APIRouter()

@router.get("/analysis/compare-prices")
async def get_compare_prices(seller_id: str = Depends(get_seller_id)):
    cache_key = "compare_prices"
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            print("Redis: Lấy danh sách so sánh giá từ cache")
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache compare_prices: {e}")

    cursor = product_compare_prices_collection.find()
    results = await cursor.to_list(length=10000)
    items = []
    for doc in results:
        doc["id"] = str(doc["_id"])
        doc.pop("_id", None)
        if isinstance(doc.get("updated_at"), datetime):
            doc["updated_at"] = doc["updated_at"].isoformat()
        items.append(doc)

    try:
        await redis_client.set(cache_key, json.dumps(items), ex=3600)
        print("Redis: Đã ghi cache compare_prices")
    except Exception as e:
        print(f"Redis: Lỗi ghi cache compare_prices: {e}")

    return items

@router.post("/analysis/sync-compare-prices")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(sync_all_pricing_data)
    return {"message": "So sánh giá bắt đầu chạy"}

async def sync_all_pricing_data():
    try:
        bq_client = bigquery.Client()

        # Múi giờ Việt Nam
        tz = timezone(timedelta(hours=7))
        now_local = datetime.now(tz)

        # Lấy giá lịch sử thị trường từ BigQuery
        print("Đang đọc dữ liệu lịch sử giá thị trường từ BigQuery...")
        market_data = {}
        try:
            market_query = """
                WITH daily_market_raw AS (
                  SELECT
                    original_query AS product_name,
                    DATE(fetched_at) AS crawl_date,
                    MIN(price) AS market_price
                  FROM `ezbiz_data.market_prices`
                  GROUP BY 1, 2
                ),
                daily_market AS (
                  SELECT
                    product_name,
                    crawl_date,
                    COALESCE(
                      market_price,
                      CASE 
                        WHEN market_price IS NULL THEN COALESCE(
                          (
                            LAST_VALUE(market_price IGNORE NULLS) OVER(PARTITION BY product_name ORDER BY crawl_date ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) + 
                            FIRST_VALUE(market_price IGNORE NULLS) OVER(PARTITION BY product_name ORDER BY crawl_date ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
                          ) / 2,
                          LAST_VALUE(market_price IGNORE NULLS) OVER(PARTITION BY product_name ORDER BY crawl_date ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 
                          FIRST_VALUE(market_price IGNORE NULLS) OVER(PARTITION BY product_name ORDER BY crawl_date ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING), 
                          0 
                        )
                      END, 0) AS market_price
                  FROM daily_market_raw
                ),
                market_with_latest AS (
                  SELECT 
                    product_name,
                    crawl_date,
                    market_price,
                    MAX(crawl_date) OVER(PARTITION BY product_name) AS latest_date
                  FROM daily_market
                ),
                market_history_calculated AS (
                  SELECT
                    product_name,
                    crawl_date,
                    market_price,
                    latest_date,
                    MAX(CASE WHEN crawl_date = latest_date THEN market_price END) OVER(PARTITION BY product_name) AS current_market_price,
                    LAST_VALUE(CASE WHEN crawl_date <= DATE_SUB(latest_date, INTERVAL 7 DAY) THEN market_price END IGNORE NULLS) OVER(
                      PARTITION BY product_name ORDER BY crawl_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
                    ) AS price_7d_ago,
                    LAST_VALUE(CASE WHEN crawl_date <= DATE_SUB(latest_date, INTERVAL 30 DAY) THEN market_price END IGNORE NULLS) OVER(
                      PARTITION BY product_name ORDER BY crawl_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
                    ) AS price_30d_ago,
                    LAST_VALUE(CASE WHEN crawl_date <= DATE_SUB(latest_date, INTERVAL 90 DAY) THEN market_price END IGNORE NULLS) OVER(
                      PARTITION BY product_name ORDER BY crawl_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
                    ) AS price_90d_ago
                  FROM market_with_latest
                )
                SELECT 
                  product_name,
                  latest_date AS ngay_cap_nhat,
                  current_market_price AS gia_thi_truong_hien_tai,
                  COALESCE(price_7d_ago, current_market_price) AS price_7d_ago,
                  COALESCE(price_30d_ago, current_market_price) AS price_30d_ago,
                  COALESCE(price_90d_ago, current_market_price) AS price_90d_ago
                FROM market_history_calculated
                QUALIFY ROW_NUMBER() OVER(PARTITION BY product_name ORDER BY crawl_date DESC) = 1
            """
            for row in bq_client.query(market_query):
                market_data[row.product_name] = {
                    "ngay_cap_nhat": row.ngay_cap_nhat,
                    "gia_thi_truong_hien_tai": row.gia_thi_truong_hien_tai,
                    "price_7d_ago": row.price_7d_ago,
                    "price_30d_ago": row.price_30d_ago,
                    "price_90d_ago": row.price_90d_ago
                }
            print(f"Lấy thành công {len(market_data)} sản phẩm giá thị trường từ BigQuery.")
        except Exception as e:
            print("Lỗi khi lấy giá thị trường từ BigQuery:", e)
            return

        # Lấy đơn hàng completed từ MongoDB
        print("Đang đọc đơn hàng từ MongoDB để tính giá bán trung bình...")
        cursor = orders_collection.find({"status": "completed"})
        orders = await cursor.to_list(length=100000)
        
        app_product_prices_curr = {}
        app_product_prices_prev = {}
        
        for doc in orders:
            created_at_utc = doc.get("createdAt")
            if not created_at_utc:
                continue
            
            if created_at_utc.tzinfo is None:
                created_at_utc = created_at_utc.replace(tzinfo=timezone.utc)
            created_at_local = created_at_utc.astimezone(tz)
            if created_at_local < now_local - timedelta(days=14):
                continue
            
            items = doc.get("items", [])
            for item in items:
                p_name = item.get("productName")
                price = item.get("price")
                qty = item.get("quantity")
                if not p_name or price is None or qty is None:
                    continue
                    
                # Phân loại khoảng thời gian
                if created_at_local >= now_local - timedelta(days=7):
                    if p_name not in app_product_prices_curr:
                        app_product_prices_curr[p_name] = []
                    app_product_prices_curr[p_name].extend([price] * qty)
                else:
                    if p_name not in app_product_prices_prev:
                        app_product_prices_prev[p_name] = []
                    app_product_prices_prev[p_name].extend([price] * qty)
                    
        # Tính giá trung bình
        app_prices = {}
        for p_name in set(list(app_product_prices_curr.keys()) + list(app_product_prices_prev.keys())):
            curr_list = app_product_prices_curr.get(p_name, [])
            prev_list = app_product_prices_prev.get(p_name, [])
            
            current_app_price = round(sum(curr_list) / len(curr_list), 0) if curr_list else 0
            app_price_7d_ago = round(sum(prev_list) / len(prev_list), 0) if prev_list else current_app_price
            
            app_prices[p_name] = {
                "current_app_price": current_app_price,
                "app_price_7d_ago": app_price_7d_ago
            }
        print(f"Đã tính giá bán trung bình cho {len(app_prices)} sản phẩm từ các đơn hàng.")

        # Đồng bộ phân tích so sánh giá xuống MongoDB
        new_product_names = []
        
        for prod_name, m_info in market_data.items():
            safe_doc_id = prod_name.replace("/", "-").strip()
            new_product_names.append(safe_doc_id)
            
            a_info = app_prices.get(prod_name, {"current_app_price": 0, "app_price_7d_ago": 0})
            
            current_market_price = m_info["gia_thi_truong_hien_tai"]
            market_price_7d_ago = m_info["price_7d_ago"]
            market_price_30d_ago = m_info["price_30d_ago"]
            market_price_90d_ago = m_info["price_90d_ago"]
            
            current_app_price = a_info["current_app_price"]
            app_price_7d_ago = a_info["app_price_7d_ago"]
            
            # Tính toán phần trăm biến động
            fluctuation_7d_percent = round(((current_market_price - market_price_7d_ago) / market_price_7d_ago * 100) if market_price_7d_ago else 0.0, 2)
            app_growth_7d_percent = round(((current_app_price - app_price_7d_ago) / app_price_7d_ago * 100) if app_price_7d_ago else 0.0, 2)
            app_vs_market_percent = round(((current_app_price - current_market_price) / current_market_price * 100) if current_market_price and current_app_price > 0 else 0.0, 2)
            
            # Thuật toán định giá đề xuất
            suggested_price = current_app_price
            if current_app_price == 0:
                suggested_price = current_market_price
            elif (fluctuation_7d_percent - app_growth_7d_percent) > 3.0:
                suggested_price = round(current_market_price * 0.99, -2)
            elif (fluctuation_7d_percent - app_growth_7d_percent) < -5.0:
                suggested_price = round(current_market_price, -2)
            elif app_vs_market_percent > 3.0:
                suggested_price = round(current_market_price * 0.99, -2)
            elif app_vs_market_percent < -10.0:
                suggested_price = round(current_market_price * 0.97, -2)
                
            # Lý do và hành động định giá đề xuất
            reason = "Tốc độ tăng trưởng của bạn và thị trường đang đồng bộ tốt, giá rất ổn định."
            action = "STABLE"
            
            if current_app_price == 0:
                reason = "Sản phẩm mới chưa kinh doanh trên hệ thống. Đề xuất giá niêm yết bằng thị trường."
                action = "SET_NEW"
            elif (fluctuation_7d_percent - app_growth_7d_percent) > 3.0:
                reason = "Thị trường đang tăng giá nhanh hơn App của bạn. Bạn nên tăng giá ngay để tối ưu biên lợi nhuận."
                action = "UP"
            elif (fluctuation_7d_percent - app_growth_7d_percent) < -5.0:
                reason = "Thị trường đang giảm giá mạnh/xả kho nhanh hơn bạn. Cần hạ giá theo để giữ khách."
                action = "DOWN"
            elif app_vs_market_percent > 3.0:
                reason = "Giá của bạn đang cao hơn thị trường. Hãy hạ nhiệt để giữ chân khách hàng."
                action = "DOWN"
            elif app_vs_market_percent < -10.0:
                reason = "Bạn đang bán rẻ hơn thị trường rất nhiều. Nên tăng nhẹ để tối ưu biên lợi nhuận."
                action = "UP"

            # Ghi đè vào MongoDB
            await product_compare_prices_collection.update_one(
                {"_id": safe_doc_id},
                {"$set": {
                    "product_name": prod_name,
                    "market_price": float(current_market_price),
                    "current_app_price": float(current_app_price),
                    "fluctuation_7d": float(fluctuation_7d_percent),
                    "app_vs_market": float(app_vs_market_percent),
                    "suggested_price": float(suggested_price),
                    "reason": reason,
                    "action": action,
                    "updated_at": datetime.now(timezone.utc)
                }},
                upsert=True
            )
            
        # Tiến hành xóa các món cũ không có trong dữ liệu so sánh mới
        delete_result = await product_compare_prices_collection.delete_many(
            {"_id": {"$nin": new_product_names}}
        )
        if delete_result.deleted_count > 0:
            print(f"Đã xóa {delete_result.deleted_count} tài liệu giá cũ không còn phù hợp khỏi MongoDB.")

        # Xóa cache Redis so sánh giá
        try:
            await redis_client.delete("compare_prices")
            print("Redis: Đã xóa cache compare_prices")
        except Exception as cache_err:
            print(f"Redis: Lỗi xóa cache compare_prices: {cache_err}")

        print("Đã hoàn tất đồng bộ phân tích và so sánh giá.")
        
    except Exception as e:
        print(f"Lỗi trong quá trình so sánh giá: {str(e)}")
        raise e