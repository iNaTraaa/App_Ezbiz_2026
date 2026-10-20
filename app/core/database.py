import os
from motor.motor_asyncio import AsyncIOMotorClient
from redis.asyncio import Redis
from dotenv import load_dotenv

load_dotenv()

MONGO_URI = os.getenv("MONGO_URI", "mongodb://admin:adminpassword@localhost:27017")
MONGO_DB_NAME = os.getenv("MONGO_DB", "ezbiz")
REDIS_HOST = os.getenv("REDIS_HOST", "localhost")
REDIS_PORT = int(os.getenv("REDIS_PORT", 6379))

# Khởi tạo clients
mongo_client = AsyncIOMotorClient(MONGO_URI, tz_aware=True)
mongo_db = mongo_client[MONGO_DB_NAME]

redis_client = Redis(
    host=REDIS_HOST,
    port=REDIS_PORT,
    decode_responses=True # Tự động decode byte sang string
)

async def check_database_connections():
    # Hàm kiểm tra kết nối tới MongoDB và Redis khi startup.
    try:
        # Kiểm tra MongoDB
        await mongo_client.admin.command('ping')
        print("MongoDB: Kết nối thành công!")
    except Exception as e:
        print(f"MongoDB: Lỗi kết nối! Chi tiết: {e}")
        
    try:
        # Kiểm tra Redis
        await redis_client.ping()
        print("Redis: Kết nối thành công!")
    except Exception as e:
        print(f"Redis: Lỗi kết nối! Chi tiết: {e}")

# Các collections 
users_collection = mongo_db["users"] # Chứa thông tin người dùng
products_collection = mongo_db["products"]  # Chứa inventory của shop
orders_collection = mongo_db["orders"] # Chứa đơn hàng
transactions_collection = mongo_db["transactions"] # Chứa các lịch sử nhập xuất kho
suppliers_collection = mongo_db["suppliers"] # Chứa thông tin nhà cung cấp
chat_sessions_collection = mongo_db["chat_sessions"] # Chứa phiên chat với AI
messages_collection = mongo_db["messages"] # Chứa các tin nhắn khi chat với AI
shop_dashboards_collection = mongo_db["shop_dashboards"] # Chứa các dữ liệu tổng quan của shop
shop_charts_collection = mongo_db["shop_charts"] # Chứa biểu đồ của shop
market_prices_collection = mongo_db["market_prices"] # Chứa giá cả thị trường
product_compare_prices_collection = mongo_db["product_compare_prices"] # Chứa giá cả so sánh sản phẩm
product_recommendations_collection = mongo_db["product_recommendations"] # Chứa đề xuất sản phẩm
sepay_transactions_collection = mongo_db["sepay_transactions"] # Chứa các giao dịch của SePay
categories_collection = mongo_db["categories"] # Chứa các danh mục
food_items_collection = mongo_db["food_items"] # Chứa thực đơn món ăn (F&B)
fnb_orders_collection = mongo_db["fnb_orders"] # Chứa đơn gọi món (F&B)
fnb_categories_collection = mongo_db["fnb_categories"] # Chứa các danh mục món ăn (F&B)
fnb_tables_collection = mongo_db["fnb_tables"] # Chứa danh sách bàn phục vụ (F&B)
fnb_dashboards = mongo_db["fnb_dashboards"] # Chứa các dữ liệu tổng quan của F&B
fnb_charts = mongo_db["fnb_charts"] # Chứa biểu đồ của F&B
predict_tax_collection = mongo_db["preidict_Tax"] # Chứa dự đoán thuế và tổng doanh thu năm nay
subscription_plans_collection = mongo_db["subscription_plans"] # Chứa danh sách các gói dịch vụ
subscription_orders_collection = mongo_db["subscription_orders"] # Chứa đơn hàng thanh toán các gói subcriptions
admin_bank_config_collection = mongo_db["admin_bank_config"] # Cấu hình tài khoản ngân hàng admin


