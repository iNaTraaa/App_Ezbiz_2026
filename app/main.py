from fastapi import FastAPI, APIRouter
import os
from dotenv import load_dotenv
import httpx
from app.auth.otp import router as otp_router
from app.auth.forgot_password import router as forgot_password_router
from app.payment.transaction import router as transaction_router
from app.auth.verify_bank import router as verify_bank_router
from app.auth.verify_bank import router as get_bank_list_router
from fastapi.middleware.cors import CORSMiddleware
from app.long_term_ai.ai_profile import router as ai_profile_router
from app.payment.generator import router as generator_router
from app.agent_collect_data.main_agent import router as agent_router
from app.analysis.sync_apriori_to_firebase import router as sync_apriori
from app.analysis.sync_compare_prices import router as sync_compare_prices
from app.predict.predict_cpi import router as predict_cpi_router
from app.predict.predict_tax import router as predict_tax_router
from app.analysis.sync_shop_performance import router as sync_shop_performance
from app.retriever.orders_to_seller_id import router as orders_to_seller_id_router
from app.core import (
    products_router,
    suppliers_router,
    orders_router,
    transactions_router,
    uploads_router,
    auth_router,
    categories_router,
    chat_router,
    check_database_connections
)
from app.core.fnb.food_items.router import router as fnb_food_items_router
from app.core.fnb.orders.router import router as fnb_orders_router
from app.core.fnb.categories.router import router as fnb_categories_router
from app.core.fnb.tables.router import router as fnb_tables_router
from app.analysis.sync_fnb_performance import router as sync_fnb_performance_router
from fastapi.staticfiles import StaticFiles

load_dotenv() 
BANK_API_KEY = os.getenv("BANK_API_KEY")
BANK_API_SECRET = os.getenv("BANK_API_SECRET")
CHAT_GPT_KEY = os.getenv("CHATGPT_KEY")
if BANK_API_KEY or BANK_API_SECRET or CHAT_GPT_KEY:
    print("Đã load thành công biến môi trường.")
else:
    print("Lỗi: Không tìm thấy biến môi trường. Vui lòng kiểm tra file .env và tên biến.")
    
app = FastAPI(title="EzBiz Backend")

app.mount("/static", StaticFiles(directory="app/static"), name="static")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"], # Cho phép tất cả các nguồn 
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth_router, tags=["Dịch vụ Auth"])
app.include_router(products_router, tags=["Dịch vụ Sản phẩm"])
app.include_router(suppliers_router, tags=["Dịch vụ Nhà cung cấp"])
app.include_router(orders_router, tags=["Dịch vụ Đơn hàng"])
app.include_router(transactions_router, tags=["Dịch vụ Giao dịch kho"])
app.include_router(uploads_router, tags=["Dịch vụ Upload"])
app.include_router(categories_router, tags=["Dịch vụ Danh mục"])
app.include_router(chat_router, tags=["Lịch sử Chat Trợ lý Thuế AI"])
app.include_router(otp_router, tags=["Dịch vụ OTP"])
app.include_router(forgot_password_router, tags=["Quên mật khẩu"])
app.include_router(transaction_router, tags=["Dịch vụ thông báo"])
app.include_router(verify_bank_router, tags=["Dịch vụ Ngân hàng"])
app.include_router(get_bank_list_router, tags=["Dịch vụ Ngân hàng"])
app.include_router(ai_profile_router, tags=["Lấy AI Profile Người Dùng"])
app.include_router(generator_router, tags=["Công cụ sinh dữ liệu mẫu"])
app.include_router(agent_router, tags=["Agent thu thập dữ liệu thị trường"])
app.include_router(sync_apriori, tags=["Chạy thuật toán Apriori và Đồng bộ dữ liệu "])
app.include_router(sync_compare_prices, tags=["So sánh giá"])
app.include_router(predict_cpi_router, tags=["Dự đoán chỉ số thị trường CPI"])
app.include_router(predict_tax_router, tags=["Dự đoán thuế và doanh thu"])
app.include_router(sync_shop_performance, tags=["Đo hiệu suất cửa hàng"])
app.include_router(orders_to_seller_id_router, tags=["Lấy đơn hàng theo ID người bán"])
app.include_router(fnb_food_items_router, tags=["F&B - Thực đơn"])
app.include_router(fnb_orders_router, tags=["F&B - Đơn hàng"])
app.include_router(fnb_categories_router, tags=["F&B - Danh mục"])
app.include_router(fnb_tables_router, tags=["F&B - Sơ đồ bàn"])
app.include_router(sync_fnb_performance_router, tags=["F&B - Báo cáo phân tích"])

#Kiểm tra credit
@app.on_event("startup")
async def check_credit_on_startup():
    # Kiểm tra kết nối MongoDB và Redis
    await check_database_connections()

    # Khởi chạy Background Task tự động hủy đơn quá hạn
    import asyncio
    from app.core.orders.router import auto_cancel_expired_orders
    asyncio.create_task(auto_cancel_expired_orders())

    # Khởi chạy Redis Pub/Sub Subscriber Bridge cho WebSocket
    from app.core.ws_bridge import redis_ws_bridge
    asyncio.create_task(redis_ws_bridge())

    # Khởi chạy Background Task tự động hủy fnb_orders quá hạn
    # from app.core.fnb.background import auto_cancel_expired_fnb_orders
    # asyncio.create_task(auto_cancel_expired_fnb_orders())


    headers = {
        "x-api-key": BANK_API_KEY,
        "x-api-secret": BANK_API_SECRET,
        "Content-Type": "application/json"
    }
    
    async with httpx.AsyncClient() as client:
        try:
            # Gọi URL kiểm tra Credit
            url = "https://api.banklookup.net/my-credit"
            res = await client.post(url, headers=headers)
            
            if res.status_code == 200:
                val = res.json().get("data", {}).get("value", 0)
                print(f"BankLookUp: Số credit còn lại: {val}")
              
            else:
                # In ra lỗi
                print(f"API báo lỗi {res.status_code}")
                print(f"Chi tiết lỗi: {res.text}") 
        except Exception as e:
            print(f"Lỗi kết nối API: {str(e)}")


@app.on_event("shutdown")
async def on_shutdown_event():
    from app.queue.enqueue import close_arq_pool
    await close_arq_pool()


@app.get("/")
def root():
    return {"message": "EzBiz Backend "}



if __name__ == "__main__":
    import uvicorn
    uvicorn.run("app.main:app", host="0.0.0.0", port=8000, reload=True)