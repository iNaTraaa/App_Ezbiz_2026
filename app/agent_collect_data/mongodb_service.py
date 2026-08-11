from app.core.database import products_collection, market_prices_collection
from datetime import datetime, timezone

class MongoDBService:
    async def get_unique_products(self):
        # Lấy danh sách tên sản phẩm duy nhất từ collection products
        products = await products_collection.distinct("name")
        return products

    async def save_market_prices(self, results):
        # Lưu kết quả quét được vào collection market_prices
        rows_to_insert = 0
        for r in results:
            if r.get("found"):
                doc = {
                    "original_query": r["original_query"],
                    "product_matched": r["product_matched"],
                    "price": r["price"],
                    "source": "BachHoaXanh",
                    "fetched_at": datetime.now(timezone.utc)
                }
                await market_prices_collection.insert_one(doc)
                rows_to_insert += 1
        print(f"Đã thêm {rows_to_insert} dòng dữ liệu giá thị trường mới vào MongoDB.")
