from motor.motor_asyncio import AsyncIOMotorClient
import os

MONGO_URL = "mongodb+srv://dbUser:GS05IAQvTguno1Wz@ezbit.emz2rk5.mongodb.net/"
client = AsyncIOMotorClient(MONGO_URL)
database = client.SmartAppDB # Tên database của bạn

async def check_db_connection():
    try:
        await client.admin.command('ping')
        print("Kết nối MongoDB thành công!")
    except Exception as e:
        print(f" Lỗi kết nối: {e}")