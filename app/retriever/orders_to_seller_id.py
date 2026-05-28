import os
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field
from typing import List
from google.cloud import bigquery
from datetime import datetime

router = APIRouter()

# Định nghĩa cấu trúc dữ liệu của từng đơn hàng trả về
class OrderItem(BaseModel):
    order_code: str = Field(..., description="Mã định danh đơn hàng")
    created_at: str = Field(..., description="Thời gian tạo đơn hàng")
    product_name: str = Field(..., description="Tên sản phẩm")
    item_price: int = Field(..., description="Giá của một sản phẩm")
    item_quantity: int = Field(..., description="Số lượng mua")
    total_price: int = Field(..., description="Tổng tiền đơn hàng")

# Định nghĩa cấu trúc dữ liệu đầu ra tổng thể của API
class SellerOrdersResponse(BaseModel):
    status: str
    seller_id: str
    total_orders: int
    data: List[OrderItem]


# Định nghĩa hàm cốt lõi xử lý gọi BigQuery Table Function 
def fetch_seller_orders_from_bq(seller_id: str):
    try:
        # Khởi tạo BigQuery Client
        bq_client = bigquery.Client()

        # Câu lệnh SQL gọi Table Function đã tạo trước đó
        query = """
            SELECT 
                order_code, 
                created_at, 
                product_name, 
                item_price, 
                item_quantity, 
                total_price
            FROM `ezbiz_data.gf_get_seller_orders_by_date`(@seller_id)
        """

        # Cấu hình tham số truyền vào an toàn chống SQL Injection
        job_config = bigquery.QueryJobConfig(
            query_parameters=[
                bigquery.ScalarQueryParameter("seller_id", "STRING", seller_id)
            ]
        )

        # Chạy truy vấn
        query_job = bq_client.query(query, job_config=job_config)
        rows = query_job.result()

        # Format dữ liệu chuẩn chỉnh trước khi ném về API
        orders_list = []
        for row in rows:
            order_data = dict(row)
            
            # Xử lý convert ngày tháng sang dạng chuỗi để Pydantic không lỗi
            if isinstance(order_data.get("created_at"), datetime):
                order_data["created_at"] = order_data["created_at"].strftime("%Y-%m-%d %H:%M:%S")
                
            # Ép kiểu số nguyên cho tiền nong và số lượng
            order_data["item_price"] = int(order_data["item_price"]) if order_data.get("item_price") else 0
            order_data["item_quantity"] = int(order_data["item_quantity"]) if order_data.get("item_quantity") else 0
            order_data["total_price"] = int(order_data["total_price"]) if order_data.get("total_price") else 0
            
            orders_list.append(order_data)
            
        return orders_list

    except Exception as e:
        raise RuntimeError(f"Lỗi khi truy vấn dữ liệu từ BigQuery: {str(e)}")


# Định nghĩa Endpoint API cho FastAPI
@router.get("/seller-orders/{seller_id}", response_model=SellerOrdersResponse)
async def get_seller_orders(seller_id: str):
    try:
        # Gọi hàm cốt lõi xử lý lấy data
        orders = fetch_seller_orders_from_bq(seller_id=seller_id)
        
        return {
            "status": "success",
            "seller_id": seller_id,
            "total_orders": len(orders),
            "data": orders
        }
        
    except RuntimeError as run_err:
        raise HTTPException(status_code=500, detail=str(run_err))
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Lỗi hệ thống: {str(e)}")


if __name__ == "__main__":
    seller_id_test = "nhap_id_shop_cua_ban_o_day" 
    
    print(f"Đang chạy thử nghiệm lấy đơn hàng cho seller: {seller_id_test}...")
    try:
        res = fetch_seller_orders_from_bq(seller_id_test)
        print("Kết quả chạy thử (lấy 2 đơn đầu tiên nếu có):", res[:2])
        print(f"Tổng số đơn lấy được: {len(res)}")
    except Exception as err:
        print("Lỗi test:", str(err))