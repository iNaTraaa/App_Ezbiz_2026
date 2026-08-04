from google.cloud import bigquery
from fastapi import APIRouter, BackgroundTasks
from app.core.database import product_recommendations_collection
from datetime import datetime, timezone

router = APIRouter()

@router.post("/analysis/sync-apriori")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(sync_apriori)
    return {"message": "Thuật toán Apriori bắt đầu chạy"}

async def sync_apriori():
    bq_client = bigquery.Client()

    print("Đang đọc kết quả Apriori từ BigQuery View...")
    query = "SELECT item_a, item_b, confidence_a_to_b FROM `ezbiz_data.view_apriori_analysis`"
    query_job = bq_client.query(query)
    
    # Gộp dữ liệu lại theo dạng món A -> Danh sách các món gợi ý đi kèm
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

    print(f"Đang đẩy {len(recommendation_map)} danh mục gợi ý lên MongoDB...")
    
    for product_name, suggestions in recommendation_map.items():
        # Dùng chính tên sản phẩm gốc làm Document ID trong MongoDB
        await product_recommendations_collection.update_one(
            {"_id": product_name},
            {"$set": {
                "items": suggestions,
                "updated_at": datetime.now(timezone.utc)
            }},
            upsert=True
        )
        print(f"Đã cập nhật gợi ý cho: {product_name}")

    # Xóa các gợi ý lỗi thời không còn xuất hiện trong kết quả phân tích mới
    new_keys = list(recommendation_map.keys())
    delete_result = await product_recommendations_collection.delete_many(
        {"_id": {"$nin": new_keys}}
    )
    if delete_result.deleted_count > 0:
        print(f"Đã xóa {delete_result.deleted_count} gợi ý lỗi thời khỏi MongoDB.")

    print("HOÀN TẤT!")

@router.get("/api/analysis/recommendations/{product_name}")
async def get_recommendations(product_name: str):
    clean_name = product_name.replace("/", "-").strip()
    doc = await product_recommendations_collection.find_one({"_id": clean_name})
    if not doc:
        return {"items": []}
    return {"items": doc.get("items", [])}