from google.cloud import bigquery
from google.cloud import firestore
from fastapi import APIRouter, BackgroundTasks

router = APIRouter()
@router.post("/analysis/sync-apriori")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(sync_apriori)
    return {"message": "Thuật toán Apriori bắt đầu chạy "}

def sync_apriori():
    bq_client = bigquery.Client()
    db = firestore.Client(project="hkd-ezbiz") 

    print("Đang đọc kết quả Apriori từ BigQuery View...")
    query = "SELECT item_a, item_b, confidence_a_to_b FROM `ezbiz_data.view_apriori_analysis`"
    query_job = bq_client.query(query)
    
    # Gộp dữ liệu lại theo dạng món A -> Danh sách các món gợi ý đi kèm, mẫu "Coca-Cola": [{"suggest_item": "Mì Hảo Hảo", "confidence": 87.5}]
    recommendation_map = {}
    
    for row in query_job:
        item_a = row.item_a.replace("/", "-").strip() if row.item_a else ""
        item_b = row.item_b.replace("/", "-").strip() if row.item_b else ""
        conf = row.confidence_a_to_b
        
        if item_a not in recommendation_map:
            recommendation_map[item_a] = []
            
        recommendation_map[item_a].append({
            "suggested_product": item_b,
            "confidence": conf
        })

    if not recommendation_map:
        print("Không có cặp sản phẩm nào thỏa mãn điều kiện Support/Confidence.")
        return
    
    # Duyệt qua từng món, sắp xếp lại danh sách gợi ý theo Confidence giảm dần
    for product_name in recommendation_map:
        recommendation_map[product_name].sort(key=lambda x: x["confidence"], reverse=True)

    print(f"Đang đẩy {len(recommendation_map)} danh mục gợi ý lên Firestore...")
    
    # Đẩy lên Firestore vào collection 'product_recommendations'
    coll_ref = db.collection("product_recommendations")

    # Lấy tất cả các Document ID đang có sẵn trên Firestore hiện tại
    print("Đang kiểm tra dữ liệu lỗi thời...")
    existing_docs = [doc.id for doc in coll_ref.stream()]

    # Thằng nào có trên Firestore nhưng ko có trong danh sách mới từ BigQuery thì xóa
    for doc_id in existing_docs:
        if doc_id not in recommendation_map:
            coll_ref.document(doc_id).delete()
            print(f"Đã xóa gợi ý lỗi thời của món: {doc_id}")
    
    for product_name, suggestions in recommendation_map.items():
        # Dùng chính tên sản phẩm gốc làm Document ID để App dễ tìm kiếm
        doc_ref = coll_ref.document(product_name)
        doc_ref.set({
            "items": suggestions,
            "updated_at": firestore.SERVER_TIMESTAMP
        })
        print(f"Đã cập nhật gợi ý cho: {product_name}")

    print("HOÀN TẤT!")

if __name__ == "__main__":
    sync_apriori()