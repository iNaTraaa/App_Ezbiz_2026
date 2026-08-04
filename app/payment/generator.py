from fastapi import APIRouter, HTTPException
from app.core.database import products_collection, orders_collection, transactions_collection
from datetime import datetime, timedelta
import random

router = APIRouter()

# Định nghĩa các nhóm sản phẩm dựa trên từ khóa để mô phỏng hành vi mua hàng thực tế
PRODUCT_BUNDLES = {
    "gia_vi": ["mắm", "nêm", "ngọt", "dầu ăn", "tương", "đường", "muối", "canh"],
    "do_uong": ["nước suối", "sting", "bò húc", "redbull", "coca", "trà xanh"],
    "bia_snack": ["bia", "hướng dương", "snack", "oishi", "bánh", "oreo", "cosy", "chocopie"],
    "sua": ["sữa", "milo", "fami", "ông thọ", "chua"],
    "ve_sinh": ["dầu gội", "clear", "lifebuoy", "xà bông", "kem đánh răng", "bàn chải"],
    "gia_dung": ["omo", "giặt", "comfort", "xả", "sunlight", "rửa chén", "giấy vệ sinh", "khăn ướt", "kotex", "bật lửa", "pin"],
    "mock": ["mì", "trứng", "xúc xích"]
}

def get_product_category(product_name):
    name_lower = product_name.lower()
    for category, keywords in PRODUCT_BUNDLES.items():
        if any(kw in name_lower for kw in keywords):
            return category
    return "khac"

@router.post("/generate-fake-data/{user_id}")
async def generate_fake_data(user_id: str, num_orders: int = 10, days_back: int = 30):
    """
    Sinh dữ liệu đơn hàng ảo với logic mua hàng theo nhóm.
    - user_id: ID của người bán.
    - num_orders: Số lượng đơn hàng muốn sinh.
    - days_back: Khoảng thời gian lùi về quá khứ (tính bằng ngày).
    """
    try:
        # Lấy danh sách sản phẩm hiện có trong kho MongoDB
        cursor = products_collection.find({"sellerId": user_id})
        products = await cursor.to_list(length=1000)
        
        if not products:
            raise HTTPException(
                status_code=404, 
                detail="User chưa có sản phẩm nào trong kho."
            )

        created_orders = 0
        orders_to_insert = []
        transactions_to_insert = []
        
        for _ in range(num_orders):
            # Số lượng sản phẩm trong 1 đơn
            n_items_in_order = random.randint(1, min(10, len(products)))
            selected_items = []
            
            # Chọn sản phẩm đầu tiên ngẫu nhiên
            first_product = random.choice(products)
            selected_items.append(first_product)
            
            # Xác định nhóm của sản phẩm đầu tiên
            category = get_product_category(first_product.get('name', ''))
            
            # Lọc ra các sản phẩm cùng nhóm
            same_category_products = [
                p for p in products 
                if get_product_category(p.get('name', '')) == category and p['_id'] != first_product['_id']
            ]

            # Tiếp tục chọn các sản phẩm còn lại
            while len(selected_items) < n_items_in_order:
                # 70% xác suất chọn sản phẩm cùng nhóm, 30% chọn ngẫu nhiên
                if same_category_products and random.random() < 0.7:
                    p = random.choice(same_category_products)
                else:
                    p = random.choice(products)
                
                if p not in selected_items:
                    selected_items.append(p)
                elif len(selected_items) >= len(products):
                    # Phòng trường hợp đã chọn hết tất cả sản phẩm
                    break

            # Hỗ trợ logic nhóm mock mì gói, trứng, xúc xích
            has_mi = any("mì" in p.get('name', '').lower() for p in selected_items)
            if has_mi:
                if random.random() < 0.7:
                    trung_candidates = [p for p in products if "trứng" in p.get('name', '').lower()]
                    xuc_xich_candidates = [p for p in products if "xúc xích" in p.get('name', '').lower()]
                    
                    trung_product = random.choice(trung_candidates) if trung_candidates else None
                    xuc_xich_product = random.choice(xuc_xich_candidates) if xuc_xich_candidates else None
                    
                    if trung_product and trung_product not in selected_items:
                        selected_items.append(trung_product)
                    if xuc_xich_product and xuc_xich_product not in selected_items:
                        selected_items.append(xuc_xich_product)

            order_items = []
            total_amount = 0
            
            # Thời gian ngẫu nhiên
            random_days = random.randint(0, days_back)
            random_hours = random.randint(0, 23)
            random_minutes = random.randint(0, 59)
            order_time = datetime.now() - timedelta(days=random_days, hours=random_hours, minutes=random_minutes)
            
            timestamp_str = order_time.strftime("%y%m%d%H%M%S")
            rand_suffix = f"{random.randint(10, 99)}"
            order_code = f"EZ{timestamp_str}{rand_suffix}"
            customer_id = f"Khách Hàng: {random.randint(100, 9999)}"
            
            for p in selected_items:
                qty = random.randint(1, 4)
                price = p.get('price', 0)
                item_total = price * qty
                total_amount += item_total
                
                pid_str = str(p['_id'])
                order_items.append({
                    "productId": pid_str,
                    "productName": p.get('name', 'Sản phẩm không tên'),
                    "quantity": qty,
                    "price": price
                })
                
                # Tính toán lượng tồn kho mới
                current_stock = p.get('stock', 100)
                new_stock = max(0, current_stock - qty)
                p['stock'] = new_stock
                
                # Cập nhật tồn kho sản phẩm trực tiếp trong MongoDB
                await products_collection.update_one(
                    {"_id": p['_id']},
                    {"$set": {"stock": new_stock}}
                )
                
                # Chuẩn bị dữ liệu transaction để insert hàng loạt
                transactions_to_insert.append({
                    "userId": user_id,
                    "productId": pid_str,
                    "productName": p.get('name', 'Sản phẩm không tên'),
                    "type": "export",
                    "quantity": qty,
                    "priceAtTime": price,
                    "totalValue": item_total,
                    "timestamp": order_time,
                    "note": f"Bán hàng (Dữ liệu mẫu): {order_code}",
                    "stockAfter": new_stock
                })

            # Chuẩn bị dữ liệu hóa đơn
            orders_to_insert.append({
                "orderCode": order_code,
                "customerId": customer_id,
                "sellerId": user_id,
                "items": order_items,
                "totalAmount": total_amount,
                "status": "completed",
                "is_printed": random.choice([True, False]),
                "createdAt": order_time,
                "payment_method": "Auto-Generated"
            })
            
            created_orders += 1

        # Lưu đơn hàng và giao dịch kho vào MongoDB
        if orders_to_insert:
            await orders_collection.insert_many(orders_to_insert)
        if transactions_to_insert:
            await transactions_collection.insert_many(transactions_to_insert)

        return {
            "status": "success", 
            "message": f"Đã sinh {num_orders} đơn hàng theo nhóm sản phẩm thành công vào MongoDB trong {days_back} ngày qua."
        }

    except Exception as e:
        print(f"Lỗi Generator: {str(e)}")
        raise HTTPException(status_code=500, detail=str(e))
