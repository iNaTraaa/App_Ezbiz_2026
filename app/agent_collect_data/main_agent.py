from .mongodb_service import MongoDBService
from .agentBHX import get_market_prices_batch
from fastapi import APIRouter, BackgroundTasks
import asyncio

router = APIRouter()

async def run_workflow():
    db = MongoDBService()
    
    # Lấy danh sách sản phẩm từ kho của mình
    print("Đang lấy danh sách sản phẩm từ MongoDB...")
    products = await db.get_unique_products()
    
    if not products:
        print("Trống trơn! Không có sản phẩm nào trong cửa hàng.")
        return

    print(f"Tìm thấy {len(products)} sản phẩm cần kiểm tra giá.")

    print("Agent bắt đầu đi dò BachHoaXanh...")
    market_data = get_market_prices_batch(products)

    # Lưu kết quả về MongoDB
    print("Đang lưu dữ liệu thị trường về MongoDB...")
    await db.save_market_prices(market_data)

    print("HOÀN TẤT!")

@router.post("/run-market-agent")
async def trigger_workflow(background_tasks: BackgroundTasks):
    background_tasks.add_task(run_workflow)
    return {"message": "Agent đã bắt đầu chạy ngầm."}

if __name__ == "__main__":
    asyncio.run(run_workflow())