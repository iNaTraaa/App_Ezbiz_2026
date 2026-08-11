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

# Các collections tiện ích để gọi trong code
users_collection = mongo_db["users"]
products_collection = mongo_db["products"]  # Chứa inventory của shop
orders_collection = mongo_db["orders"]
transactions_collection = mongo_db["transactions"]
suppliers_collection = mongo_db["suppliers"]
chat_sessions_collection = mongo_db["chat_sessions"]
messages_collection = mongo_db["messages"]
shop_dashboards_collection = mongo_db["shop_dashboards"]
shop_charts_collection = mongo_db["shop_charts"]
market_prices_collection = mongo_db["market_prices"]
product_compare_prices_collection = mongo_db["product_compare_prices"]
product_recommendations_collection = mongo_db["product_recommendations"]
sepay_transactions_collection = mongo_db["sepay_transactions"]
categories_collection = mongo_db["categories"]
