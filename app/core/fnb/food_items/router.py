import json  
import re  
from fastapi import APIRouter, HTTPException, Depends, BackgroundTasks 
from typing import List, Optional 
from pydantic import BaseModel, Field 
from datetime import datetime, timezone  
from bson import ObjectId 

from app.core.database import food_items_collection, fnb_categories_collection, fnb_orders_collection, redis_client 
from app.core.utils import get_seller_id, get_id_query  
from app.analysis.sync_fnb_performance import invalidate_fnb_analysis_cache, sync_fnb_overall_performance  

# Router riêng cho module "món ăn" thuộc nhóm F&B 
router = APIRouter(prefix="/api/fnb/food-items")


async def invalidate_fnb_food_items_cache(seller_id: str):
    """
    Xoá cache danh sách món ăn (F&B) của shop.
    Hàm này được gọi mỗi khi có thao tác ghi (tạo/sửa/xoá/bật tắt bán)
    để đảm bảo dữ liệu trả về luôn mới, tránh cache cũ gây sai lệch.
    """
    try:
        # Xoá tất cả key cache danh sách món theo pattern (mọi category + mọi từ khoá tìm kiếm)
        pattern = f"fnb_food_items:{seller_id}:*"
        keys = await redis_client.keys(pattern)
        if keys:
            await redis_client.delete(*keys)
            print(f"Redis: Đã xoá {len(keys)} key cache food_items của Shop {seller_id}")
        # Xoá thêm cache danh sách category vì có thể danh mục cũng đã thay đổi
        await redis_client.delete(f"fnb_food_items_categories:{seller_id}")
        await redis_client.delete(f"fnb_food_items_by_category:{seller_id}")
        await redis_client.delete(f"fnb_categories:{seller_id}")
        await redis_client.delete(f"fnb_categories_counts:{seller_id}")
    except Exception as e:
        # Cache là phụ, nếu lỗi Redis vẫn cho request chạy tiếp, chỉ log lại
        print(f"Redis: Lỗi khi xoá cache food_items: {e}")


# Schema chung cho một món ăn, dùng làm base cho cả request tạo và response trả về
class FoodItemBase(BaseModel):
    name: str  # Tên món, hiển thị cho khách hàng
    price: float  # Giá bán hiện tại của món
    category: str  # Phân loại món (vd: "Đồ uống", "Món chính"...)
    description: Optional[str] = ""  # Mô tả chi tiết, không bắt buộc
    imageUrl: Optional[str] = None  # Link ảnh minh hoạ, không bắt buộc
    isAvailable: bool = True  # Trạng thái bán: True = đang bán, False = tạm hết


# Schema dùng riêng cho request tạo mới - hiện tại giống base, giữ riêng để dễ mở rộng sau này
class FoodItemCreate(FoodItemBase):
    pass


# Schema cho request cập nhật: mọi trường đều tuỳ chọn, chỉ gửi trường nào thì sửa trường đó
class FoodItemUpdate(BaseModel):
    name: Optional[str] = None
    price: Optional[float] = None
    category: Optional[str] = None
    description: Optional[str] = None
    imageUrl: Optional[str] = None
    isAvailable: Optional[bool] = None


# Schema trả về cho client: thêm id (string), sellerId và các mốc thời gian từ MongoDB
class FoodItemResponse(FoodItemBase):
    id: str  # ObjectId của Mongo được ép sang string cho dễ dùng ở frontend
    sellerId: str  # ID shop sở hữu món này
    createdAt: Optional[datetime] = None  # Thời điểm tạo món
    updatedAt: Optional[datetime] = None  # Thời điểm cập nhật gần nhất


# Body riêng cho API bật/tắt bán nhanh - chỉ cần trạng thái cần thay đổi
class AvailabilityPatch(BaseModel):
    isAvailable: bool


class FnbCategoryCreate(BaseModel):
    name: str


class CategoryWithItemsResponse(BaseModel):
    category: str
    items: List[FoodItemResponse]


# Hàm tiện ích: chuyển document MongoDB sang dạng dict sạch sẽ để trả qua Pydantic/FastAPI
def _serialize(doc: dict) -> dict:
    doc["id"] = str(doc["_id"])  # Đổi _id (ObjectId) thành id (string) cho client
    doc.pop("_id", None)  # Bỏ _id cũ để tránh trùng và lộ kiểu ObjectId
    return doc


# API lấy danh sách món ăn của shop hiện tại, hỗ trợ lọc theo category và tìm theo tên
@router.get("", response_model=List[FoodItemResponse])
async def list_food_items(
    category: Optional[str] = None,  # Lọc theo phân loại (vd: "Món chính"), None = lấy tất cả
    q: Optional[str] = None,  # Từ khoá tìm kiếm theo tên món
    seller_id: str = Depends(get_seller_id)  # Lấy seller_id từ token đăng nhập
):
    # Chuẩn hoá tham số để tạo key cache thống nhất (tránh phân biệt "all" vs None)
    cat_str = category if category else "all"
    q_str = q.strip() if q else ""
    cache_key = f"fnb_food_items:{seller_id}:{cat_str}:{q_str}"

    # Thử đọc cache trước - nếu có thì trả về luôn cho nhanh
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            return json.loads(cached)
    except Exception as e:
        # Redis chỉ là tối ưu, nếu lỗi thì fallback xuống query MongoDB
        print(f"Redis: Lỗi đọc cache food_items: {e}")

    # Không có cache thì build query truy vấn MongoDB
    query: dict = {"sellerId": seller_id}  # Luôn giới hạn món theo shop hiện tại
    # Lọc theo category, bỏ qua giá trị placeholder "Phân loại" gửi từ frontend
    if category and category != "Phân loại":
        query["category"] = category
    if q_str:
        # Tìm theo tên, không phân biệt hoa thường; dùng re.escape để tránh ký tự đặc biệt làm hỏng regex
        query["name"] = {"$regex": re.escape(q_str), "$options": "i"}

    # Lấy tối đa 1000 món đủ dùng cho shop nhỏ/vừa
    cursor = food_items_collection.find(query)
    results = await cursor.to_list(length=1000)
    items = [_serialize(doc) for doc in results]  # Chuẩn hoá _id -> id

    # Ghi kết quả vào cache 1 giờ cho những lần gọi sau
    try:
        await redis_client.set(cache_key, json.dumps(items, default=str), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache food_items: {e}")

    return items


# API trả về danh sách các category duy nhất đang được dùng hoặc đã được tạo bởi shop
@router.get("/categories", response_model=List[str])
async def list_food_item_categories(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_food_items_categories:{seller_id}"
    # Đọc cache trước
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache categories: {e}")

    # Lấy categories được tạo thủ công trong fnb_categories
    created_cursor = fnb_categories_collection.find({"sellerId": seller_id})
    created_results = await created_cursor.to_list(length=1000)
    cats = {doc.get("name", "").strip() for doc in created_results if doc.get("name")}

    # Lấy categories từ các món ăn hiện có (để tương thích ngược)
    food_cursor = food_items_collection.find({"sellerId": seller_id})
    food_results = await food_cursor.to_list(length=1000)
    for doc in food_results:
        cat = doc.get("category", "")
        if cat:
            cats.add(cat.strip())

    out = sorted(list(cats))  # Sắp xếp để frontend hiển thị ổn định
    # Ghi cache 1 giờ cho các lần gọi sau
    try:
        await redis_client.set(cache_key, json.dumps(out), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache categories: {e}")
    return out


# API tạo danh mục món ăn mới cho shop hiện tại
@router.post("/categories")
async def create_fnb_category(
    data: FnbCategoryCreate,
    seller_id: str = Depends(get_seller_id)
):
    name_clean = data.name.strip()
    if not name_clean:
        raise HTTPException(status_code=400, detail="Tên danh mục không được để trống")
    
    # Kiểm tra xem danh mục đã tồn tại chưa
    exist = await fnb_categories_collection.find_one({"name": name_clean, "sellerId": seller_id})
    if exist:
        raise HTTPException(status_code=400, detail="Danh mục này đã tồn tại")
        
    doc = {
        "name": name_clean,
        "sellerId": seller_id,
        "createdAt": datetime.now(timezone.utc)
    }
    result = await fnb_categories_collection.insert_one(doc)
    
    # Xoá cache categories của shop để hiển thị danh mục mới
    try:
        await redis_client.delete(f"fnb_food_items_categories:{seller_id}")
        await redis_client.delete(f"fnb_food_items_by_category:{seller_id}")
    except Exception as e:
        print(f"Redis: Lỗi xoá cache categories: {e}")
        
    return {"id": str(result.inserted_id), "name": name_clean}


# API lấy chi tiết món ăn phân nhóm theo danh mục
@router.get("/categories/detail", response_model=List[CategoryWithItemsResponse])
async def list_food_items_grouped_by_category(seller_id: str = Depends(get_seller_id)):
    cache_key = f"fnb_food_items_by_category:{seller_id}"
    
    # Đọc cache trước
    try:
        cached = await redis_client.get(cache_key)
        if cached:
            return json.loads(cached)
    except Exception as e:
        print(f"Redis: Lỗi đọc cache fnb_food_items_by_category: {e}")

    # Lấy toàn bộ danh mục được tạo thủ công của shop
    created_cursor = fnb_categories_collection.find({"sellerId": seller_id})
    created_results = await created_cursor.to_list(length=1000)
    categories = [doc.get("name", "").strip() for doc in created_results if doc.get("name")]
    
    # Lấy toàn bộ món ăn của shop
    food_cursor = food_items_collection.find({"sellerId": seller_id})
    food_results = await food_cursor.to_list(length=1000)
    
    # Nhóm các món ăn theo danh mục
    category_map = {}
    
    # Khởi tạo danh mục đã đăng ký trước để giữ nguyên thứ tự hoặc có danh mục trống
    for cat in categories:
        category_map[cat] = []
        
    # Cho các món ăn vào nhóm tương ứng
    for doc in food_results:
        item = _serialize(doc)
        cat = item.get("category", "").strip()
        if not cat:
            cat = "Chưa phân loại"  # Gộp các món không có danh mục
        if cat not in category_map:
            category_map[cat] = []
        category_map[cat].append(item)
        
    # Tạo danh sách kết quả
    out = []
    for cat, items in category_map.items():
        out.append({
            "category": cat,
            "items": items
        })
        
    # Sắp xếp kết quả: đẩy "Chưa phân loại" xuống cuối nếu có, còn lại xếp theo bảng chữ cái
    out.sort(key=lambda x: (x["category"] == "Chưa phân loại", x["category"]))
    
    # Ghi cache 1 giờ
    try:
        await redis_client.set(cache_key, json.dumps(out, default=str), ex=3600)
    except Exception as e:
        print(f"Redis: Lỗi ghi cache fnb_food_items_by_category: {e}")
        
    return out


# API lấy chi tiết 1 món theo id
@router.get("/{item_id}", response_model=FoodItemResponse)
async def get_food_item(item_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(item_id)  # Helper tự nhận diện ObjectId hoặc string id
    query["sellerId"] = seller_id  # Khoá theo shop để không xem được món của shop khác
    doc = await food_items_collection.find_one(query)
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy món ăn")
    return _serialize(doc)


# API tạo món mới cho shop hiện tại
@router.post("", response_model=FoodItemResponse)
async def create_food_item(data: FoodItemCreate, seller_id: str = Depends(get_seller_id)):
    now = datetime.now(timezone.utc)  # Lấy thời gian UTC làm mốc tạo/cập nhật
    doc = data.dict()
    doc["sellerId"] = seller_id  # Gắn món vào shop đang đăng nhập
    doc["createdAt"] = now
    doc["updatedAt"] = now

    result = await food_items_collection.insert_one(doc)
    doc["_id"] = result.inserted_id  # Gắn id vừa sinh để trả về cho client
    # Mọi thao tác ghi đều phải xoá cache để lần đọc sau không trả về dữ liệu cũ
    await invalidate_fnb_food_items_cache(seller_id)
    return _serialize(doc)


# API cập nhật món - chỉ cập nhật các trường client thực sự gửi lên
@router.put("/{item_id}", response_model=FoodItemResponse)
async def update_food_item(
    item_id: str,
    data: FoodItemUpdate,
    background_tasks: BackgroundTasks,
    seller_id: str = Depends(get_seller_id)
):
    query = get_id_query(item_id)
    query["sellerId"] = seller_id  # Đảm bảo shop hiện tại sở hữu món này

    # exclude_unset=True: chỉ lấy những trường client gửi; loại thêm None để tránh ghi đè giá trị thật bằng null
    update_data = {k: v for k, v in data.dict(exclude_unset=True).items() if v is not None}
    if not update_data:
        # Tránh update rỗng vừa tốn query vừa không có ý nghĩa
        raise HTTPException(status_code=400, detail="Không có trường nào để cập nhật")
    update_data["updatedAt"] = datetime.now(timezone.utc)

    result = await food_items_collection.update_one(query, {"$set": update_data})
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy món ăn để cập nhật")

    # Nếu đổi tên món ăn, cập nhật tên mới vào các đơn hàng F&B hiện tại và xóa cache báo cáo
    if "name" in update_data:
        name_clean = update_data["name"].strip()
        if name_clean:
            await fnb_orders_collection.update_many(
                {"sellerId": seller_id, "items.foodItemId": item_id},
                {"$set": {"items.$.foodItemName": name_clean}}
            )
            await invalidate_fnb_analysis_cache(seller_id)
            from app.queue.enqueue import enqueue_job
            await enqueue_job("sync_fnb_performance_job", seller_id)

    # Cập nhật xong thì xoá cache để danh sách phản ánh dữ liệu mới
    await invalidate_fnb_food_items_cache(seller_id)
    doc = await food_items_collection.find_one(query)
    return _serialize(doc)


# API bật/tắt bán nhanh - chỉ đổi trường isAvailable, dùng cho nút "tạm hết món" ở app quản lý
@router.patch("/{item_id}/availability", response_model=FoodItemResponse)
async def toggle_availability(
    item_id: str,
    data: AvailabilityPatch,
    seller_id: str = Depends(get_seller_id)
):
    query = get_id_query(item_id)
    query["sellerId"] = seller_id
    result = await food_items_collection.update_one(
        query,
        {"$set": {"isAvailable": data.isAvailable, "updatedAt": datetime.now(timezone.utc)}}
    )
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy món ăn")

    await invalidate_fnb_food_items_cache(seller_id)
    doc = await food_items_collection.find_one(query)
    return _serialize(doc)


# API xoá món khỏi menu của shop
@router.delete("/{item_id}")
async def delete_food_item(item_id: str, seller_id: str = Depends(get_seller_id)):
    query = get_id_query(item_id)
    query["sellerId"] = seller_id  # Chỉ cho phép shop hiện tại xoá món của mình
    result = await food_items_collection.delete_one(query)
    if result.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Không tìm thấy món ăn để xoá")

    # Xoá món cũng ảnh hưởng tới cache danh sách và có thể ảnh hưởng cả category
    await invalidate_fnb_food_items_cache(seller_id)
    return {"status": "success", "message": "Đã xoá món ăn"}
