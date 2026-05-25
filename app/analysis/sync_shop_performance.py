from google.cloud import bigquery
from google.cloud import firestore
from fastapi import APIRouter, BackgroundTasks

router = APIRouter()
@router.post("/analysis/sync-shop-performance")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(sync_shop_overall_performance)
    return {"message": "Đồng bộ hiệu suất cửa hàng bắt đầu chạy "}


def sync_shop_overall_performance():
    try:
        bq_client = bigquery.Client()
        db = firestore.Client(project="hkd-ezbiz")

        query = """
            SELECT
                shop_id,
                doanh_thu_hom_nay,
                doanh_thu_tuan_nay,
                doanh_thu_thang_nay,
                doanh_thu_nam_nay,
                san_luong_hom_nay,
                san_luong_tuan_nay,
                san_luong_thang_nay,
                san_luong_nam_nay,
                growth_revenue_1d_percent,
                growth_revenue_7d_percent,
                growth_revenue_30d_percent,
                growth_revenue_365d_percent,
                growth_volume_1d_percent,
                growth_volume_7d_percent,
                growth_volume_30d_percent,
                growth_volume_365d_percent,
                store_price_vs_market_percent
            FROM `ezbiz_data.view_shop_overall_performance`
            WHERE shop_id IS NOT NULL
        """

        print("Đang truy vấn dữ liệu hiệu suất tổng quan từ BigQuery View...")
        query_job = bq_client.query(query)
        rows = query_job.result() 

        # Tiến hành gom Batch (tối đa 500 docs) đẩy lên Firestore để tối ưu tốc độ
        batch = db.batch()
        count = 0
        total_synced = 0

        for row in rows:
            shop_id = row.shop_id
            
            doc_data = {
                "shop_id": shop_id,
                
                # Doanh thu thực tế
                "doanh_thu_hom_nay": int(row.doanh_thu_hom_nay) if row.doanh_thu_hom_nay is not None else 0,
                "doanh_thu_tuan_nay": int(row.doanh_thu_tuan_nay) if row.doanh_thu_tuan_nay is not None else 0,
                "doanh_thu_thang_nay": int(row.doanh_thu_thang_nay) if row.doanh_thu_thang_nay is not None else 0,
                "doanh_thu_nam_nay": int(row.doanh_thu_nam_nay) if row.doanh_thu_nam_nay is not None else 0,
                
                # Sản lượng thực tế
                "san_luong_hom_nay": int(row.san_luong_hom_nay) if row.san_luong_hom_nay is not None else 0,
                "san_luong_tuan_nay": int(row.san_luong_tuan_nay) if row.san_luong_tuan_nay is not None else 0,
                "san_luong_thang_nay": int(row.san_luong_thang_nay) if row.san_luong_thang_nay is not None else 0,
                "san_luong_nam_nay": int(row.san_luong_nam_nay) if row.san_luong_nam_nay is not None else 0,
                
                # Tỷ lệ % tăng trưởng doanh thu
                "growth_revenue_1d_percent": float(row.growth_revenue_1d_percent) if row.growth_revenue_1d_percent is not None else 0.0,
                "growth_revenue_7d_percent": float(row.growth_revenue_7d_percent) if row.growth_revenue_7d_percent is not None else 0.0,
                "growth_revenue_30d_percent": float(row.growth_revenue_30d_percent) if row.growth_revenue_30d_percent is not None else 0.0,
                "growth_revenue_365d_percent": float(row.growth_revenue_365d_percent) if row.growth_revenue_365d_percent is not None else 0.0,

                # Tỷ lệ % tăng trưởng sản lượng
                "growth_volume_1d_percent": float(row.growth_volume_1d_percent) if row.growth_volume_1d_percent is not None else 0.0,
                "growth_volume_7d_percent": float(row.growth_volume_7d_percent) if row.growth_volume_7d_percent is not None else 0.0,
                "growth_volume_30d_percent": float(row.growth_volume_30d_percent) if row.growth_volume_30d_percent is not None else 0.0,
                "growth_volume_365d_percent": float(row.growth_volume_365d_percent) if row.growth_volume_365d_percent is not None else 0.0,
                
                # Chỉ số giá so với thị trường
                "store_price_vs_market_percent": float(row.store_price_vs_market_percent) if row.store_price_vs_market_percent is not None else 0.0,
                "updated_at": firestore.SERVER_TIMESTAMP 
            }

            # Tạo reference trỏ thẳng vào doc: shop_dashboards/{shop_id}
            doc_ref = db.collection("shop_dashboards").document(shop_id)
            batch.set(doc_ref, doc_data, merge=True)
            
            count += 1
            total_synced += 1

            # Cứ đủ 500 shop thì commit một lần tránh quá tải giới hạn Firebase
            if count == 500:
                batch.commit()
                print(f"Đã commit Batch thành công! Đã đồng bộ {total_synced} shop.")
                batch = db.batch() 
                count = 0

        # Commit nốt số lượng shop còn thừa ở cuối danh sách
        if count > 0:
            batch.commit()

        print(f"Đã đẩy thành công dữ liệu {total_synced} shop lên Firestore!")

    except Exception as e:
        print(f"Xảy ra lỗi: {str(e)}")
        raise e

if __name__ == "__main__":
    sync_shop_overall_performance()