from google.cloud import bigquery
from google.cloud import firestore
from fastapi import APIRouter, BackgroundTasks


router = APIRouter()
@router.post("/analysis/sync-compare-prices")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(sync_all_pricing_data)
    return {"message": "So sánh giá bắt đầu chạy "}

def sync_all_pricing_data():
    bq_client = bigquery.Client()
    db = firestore.Client(project="hkd-ezbiz")

    print("Đang đọc dữ liệu Thu thập giá từ trong BigQuery...")
    query = """
        SELECT 
            product_name,
            gia_thi_truong_hien_tai,
            gia_tren_app_cua_toi,
            fluctuation_7d_percent,
            app_vs_market_percent,
            suggested_price,
            pricing_reason,
            action_status
        FROM `ezbiz_data.view_compare_prices`
    """
    query_job = bq_client.query(query)
    
    coll_ref = db.collection("product_compare_prices")
    
    print("Dọn rác dữ liệu cũ lỗi thời trên Firestore...")
    existing_docs = [doc.id for doc in coll_ref.stream()]
    new_product_names = []
    
    print("Đang đồng bộ cục data tối ưu xuống Firestore...")
    for row in query_job:
        # Xử lý dấu "/" trong tên sản phẩm để bảo vệ Document ID an toàn
        safe_doc_id = row.product_name.replace("/", "-").strip()
        new_product_names.append(safe_doc_id)
        
        doc_ref = coll_ref.document(safe_doc_id)
        doc_ref.set({
            "product_name": row.product_name,
            "market_price": row.gia_thi_truong_hien_tai,
            "current_app_price": row.gia_tren_app_cua_toi,
            "fluctuation_7d": row.fluctuation_7d_percent,
            "app_vs_market": row.app_vs_market_percent,
            "suggested_price": row.suggested_price,
            "reason": row.pricing_reason,
            "action": row.action_status,
            "updated_at": firestore.SERVER_TIMESTAMP
        })
        
    # Tiến hành xóa các món cũ không có trong dữ liệu mới
    for old_id in existing_docs:
        if old_id not in new_product_names:
            coll_ref.document(old_id).delete()
            print(f"Đã xóa dữ liệu cũ của món: {old_id}")

    print("Đã hoàn tất đồng bộ phân tích và so sánh giá");

if __name__ == "__main__":
    sync_all_pricing_data()