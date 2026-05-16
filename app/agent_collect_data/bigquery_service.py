from google.cloud import bigquery
import datetime

class BigQueryService:
    def __init__(self):
        # dùng file JSON set trong GOOGLE_APPLICATION_CREDENTIALS
        self.client = bigquery.Client()
        self.dataset_id = "ezbiz_data"

    def get_unique_products(self): #Lấy danh sách sản phẩm duy nhất từ View bạn đã tạo
        query = f"SELECT DISTINCT product_name FROM `{self.dataset_id}.view_processed_orders`"
        query_job = self.client.query(query)
        products = [row.product_name for row in query_job]
        return products

    def save_market_prices(self, results): #Lưu kết quả quét được vào bảng market_prices
        table_id = f"{self.dataset_id}.market_prices"
        
        # Thêm thời gian thu thập dữ liệu
        rows_to_insert = []
        for r in results:
            if r.get("found"):
                rows_to_insert.append({
                    "original_query": r["original_query"],
                    "product_matched": r["product_matched"],
                    "price": r["price"],
                    "source": "BachHoaXanh",
                    "fetched_at": datetime.datetime.now().isoformat()
                })

        if not rows_to_insert:
            print("Không có dữ liệu mới để lưu.")
            return

        # Tự động tạo bảng nếu chưa có và insert dữ liệu
        job_config = bigquery.LoadJobConfig(
            write_disposition="WRITE_APPEND", # Ghi thêm vào cuối bảng
            source_format=bigquery.SourceFormat.NEWLINE_DELIMITED_JSON,
            autodetect=True # Tự động tạo Schema
        )

        job = self.client.load_table_from_json(rows_to_insert, table_id, job_config=job_config)
        job.result() # Đợi job hoàn thành
        print(f"Đã đẩy {len(rows_to_insert)} dòng vào bảng {table_id}")