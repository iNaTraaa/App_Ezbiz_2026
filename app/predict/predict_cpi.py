import os
import numpy as np
import tensorflow as tf
import joblib
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field
from typing import List

router = APIRouter()

# Định nghĩa cấu trúc dữ liệu đầu vào 
class CPIRequest(BaseModel):
    cpi_history: List[float] = Field(..., example=[108.56, 109.51, 110.43], description="Danh sách chỉ số CPI của 3 tháng gần nhất")
    target_month: int = Field(..., ge=1, le=12, example=5, description="Tháng cần dự đoán (1-12)")

# Định nghĩa cấu trúc dữ liệu đầu ra 
class CPIResponse(BaseModel):
    status: str
    label: int
    label_text: str
    confidence: float
    advice: str

# Định nghĩa hàm cốt lõi xử lý dự đoán
def predict_next_month_cpi(cpi_history: List[float], target_month: int):
    if len(cpi_history) != 3:
        raise ValueError("Bạn phải cung cấp chính xác chỉ số CPI của 3 tháng gần nhất!")

    # Tải mô hình GRU tối ưu và bộ Scaler đã lưu lên memory 
    base_dir = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    model_path = os.path.join(base_dir, 'model', 'models_best', 'best_gru_retail_model.keras')
    scaler_path = os.path.join(base_dir, 'data', 'scaler_return.pkl')

    model = tf.keras.models.load_model(model_path)
    scaler = joblib.load(scaler_path)

    # Tính Tốc độ tăng trưởng liên hoàn (Monthly Return)
    returns = []
    for i in range(1, len(cpi_history)):
        pct_change = (cpi_history[i] - cpi_history[i-1]) / cpi_history[i-1]
        returns.append(pct_change)
    
    # Giả lập mốc đầu tiên bằng giá trị trung bình để đủ look_back=3
    returns.insert(0, np.mean(returns)) 
    
    # Chuẩn hóa (Scale)
    returns_scaled = scaler.transform(np.array(returns).reshape(-1, 1)).flatten()

    # Mã hóa Tháng mục tiêu thành tọa độ Sine/Cosine
    sin_month = np.sin(2 * np.pi * target_month / 12)
    cos_month = np.cos(2 * np.pi * target_month / 12)

    # Gom các tính năng
    features = []
    for r in returns_scaled:
        features.append([r, sin_month, cos_month])
    
    features = np.array(features, dtype=np.float32)
    input_data = np.expand_dims(features, axis=0)

    # Đưa vào mô hình GRU để dự đoán
    prediction_probs = model.predict(input_data, verbose=0)
    predicted_class = np.argmax(prediction_probs, axis=1)[0]
    confidence = float(prediction_probs[0][predicted_class] * 100) # Ép kiểu về float thuần Python để tạo JSON

    # Giải mã kết quả
    class_mapping = {
        0: (-1, "XUỐNG (-1)", "Giá cả thị trường có xu hướng giảm, nên cân nhắc nhập hàng vừa phải."),
        1: (0, "ĐI NGANG (0)", "Thị trường ổn định, nếu tình hình kinh doanh của bạn cũng đang ổn định thì nên giữ nguyên chiến lược bán hàng hiện tại."),
        2: (1, "LÊN (1)", "CPI có xu hướng tăng cao! Sức mua có thể biến động hoặc giá vốn tăng, hãy chuẩn bị vốn.")
    }
    
    raw_label, label_text, advice = class_mapping[predicted_class]
    
    return raw_label, label_text, confidence, advice

@router.post("/predict-cpi", response_model=CPIResponse)
async def trigger_workflow(payload: CPIRequest):
    try:
        # Lấy dữ liệu bóc tách từ request của người dùng gửi lên
        raw_label, label_text, confidence, advice = predict_next_month_cpi(
            cpi_history=payload.cpi_history, 
            target_month=payload.target_month
        )
        
        return {
            "status": "success",
            "label": raw_label,
            "label_text": label_text,
            "confidence": round(confidence, 2),
            "advice": advice
        }
        
    except ValueError as val_err:
        raise HTTPException(status_code=400, detail=str(val_err))
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Lỗi hệ thống AI: {str(e)}")

if __name__ == "__main__":
    cpi_data_test = [108.56, 109.51, 110.43]
    target_month_test = 5
    res = predict_next_month_cpi(cpi_data_test, target_month=target_month_test)
    print("Test kết quả:", res)