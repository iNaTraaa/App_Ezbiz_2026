from .bigquery_service import BigQueryService
from .agentBHX import get_market_prices_batch
from fastapi import APIRouter, BackgroundTasks

router = APIRouter()

def run_workflow():
    bq = BigQueryService()
    
    # Lấy danh sách sản phẩm từ kho của mình
    print("Đang lấy danh sách sản phẩm từ BigQuery...")
    products = bq.get_unique_products()
    
    if not products:
        print("Trống trơn! Không có sản phẩm nào trong View.")
        return

    print(f"Tìm thấy {len(products)} sản phẩm cần kiểm tra giá.")

    print("Agent bắt đầu đi dò BachHoaXanh...")
    market_data = get_market_prices_batch(products)

    # Lưu kết quả về BigQuery
    print("Đang lưu dữ liệu thị trường về BigQuery...")
    bq.save_market_prices(market_data)

    print("HOÀN TẤT!")

@router.post("/run-market-agent")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(run_workflow)
    return {"message": "Agent đã bắt đầu chạy ngầm."}

if __name__ == "__main__":
    run_workflow()