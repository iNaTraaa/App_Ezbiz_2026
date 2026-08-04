from google.cloud import bigquery
from fastapi import APIRouter, BackgroundTasks
from app.core.database import orders_collection, shop_dashboards_collection
from datetime import datetime, timedelta, timezone

router = APIRouter()

@router.post("/analysis/sync-shop-performance")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(sync_shop_overall_performance)
    return {"message": "Đồng bộ hiệu suất cửa hàng bắt đầu chạy"}

async def sync_shop_overall_performance(seller_id: str = None):
    try:
        # Khởi tạo BigQuery Client
        bq_client = bigquery.Client()

        # Lấy giá thị trường hiện tại từ BigQuery
        print("Đang đọc dữ liệu giá thị trường từ BigQuery...")
        market_prices = {}
        try:
            market_query = """
                SELECT original_query AS product_name, price 
                FROM `hkd-ezbiz.ezbiz_data.market_prices`
                QUALIFY ROW_NUMBER() OVER(PARTITION BY original_query ORDER BY fetched_at DESC) = 1
            """
            for row in bq_client.query(market_query):
                market_prices[row.product_name] = row.price
            print(f"Lấy thành công {len(market_prices)} sản phẩm từ BigQuery.")
        except Exception as bq_err:
            print(f"Lỗi khi đọc BigQuery (sẽ mặc định không so sánh giá): {str(bq_err)}")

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

            # Lưu vào MongoDB collection shop_dashboards
            await shop_dashboards_collection.update_one(
                {"_id": s_id},
                {"$set": doc_data},
                upsert=True
            )
            total_synced += 1

        print(f"Đã cập nhật thành công dữ liệu {total_synced} shop từ MongoDB lên shop_dashboards!")

    except Exception as e:
        print(f"Xảy ra lỗi trong quá trình đồng bộ: {str(e)}")
        raise e