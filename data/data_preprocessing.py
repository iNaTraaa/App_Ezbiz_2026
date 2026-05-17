import pandas as pd
import numpy as np
from sklearn.preprocessing import MinMaxScaler
import joblib
import os

def assign_new_label(monthly_return_value): # Hàm thiết lập ngưỡng tùy chỉnh
    if pd.isna(monthly_return_value):
        return 0 # Dòng đầu tiên không có dữ liệu quá khứ thì mặc định đi ngang
    
    pct = monthly_return_value * 100 # Đổi từ thập phân sang phần trăm
    
    # Thiết lập ngưỡng 
    if pct > 0.45:
        return 1   # Lên
    elif pct < -0.10:
        return -1  # Xuống
    else:
        return 0   # Đi Ngang

def preprocess_data(file_path, look_back=3):
    # Đọc dữ liệu từ file CSV gốc
    df = pd.read_csv(file_path)
    
    # Tính Tốc độ tăng trưởng liên hoàn (Monthly Return)
    df['Monthly_Return'] = df['CPI_Index'].pct_change()
    
    # Tự động đánh nhãn
    df['Label'] = df['Monthly_Return'].apply(assign_new_label)
    df.to_csv(file_path, index=False)
    print(f"-> Đã cập nhật nhãn mới dựa trên ngưỡng cân bằng và lưu đè vào file: {file_path}")
    
    # Xóa dòng đầu tiên vì không có dữ liệu tháng trước để tính phần trăm
    df = df.dropna(subset=['Monthly_Return']).reset_index(drop=True)
    
    # Mã hóa Tháng thành tọa độ Sine và Cosine để giữ tính chu kỳ
    df['Sin_Month'] = np.sin(2 * np.pi * df['Month'] / 12)
    df['Cos_Month'] = np.cos(2 * np.pi * df['Month'] / 12)
    
    # Chuẩn hóa tính năng Monthly_Return về khoảng [0, 1]
    scaler = MinMaxScaler(feature_range=(0, 1))
    df['Monthly_Return_Scaled'] = scaler.fit_transform(df[['Monthly_Return']])
    
    # Lưu lại bộ scaler để sau này app thực tế dùng để giải nén dữ liệu
    joblib.dump(scaler, 'data/scaler_return.pkl')
    
    # Chuẩn bị tập các tính năng đầu vào gồm: Tốc độ tăng trưởng đã scale, Tọa độ Sin tháng, Tọa độ Cos tháng
    features = df[['Monthly_Return_Scaled', 'Sin_Month', 'Cos_Month']].values
    
    # Đổi nhãn mục tiêu (-1, 0, 1) sang dạng chỉ số (0, 1, 2) để Keras hiểu: -1 (Xuống) -> 0 | 0 (Ngang) -> 1 | 1 (Lên) -> 2
    labels = df['Label'].values + 1
    
    # Cửa sổ trượt (Sliding Window) cho mô hình GRU
    X, y = [], []
    # Chạy đến len(features) - look_back - 1 vì dòng cuối cùng có nhãn không xác định cho tương lai
    for i in range(len(features) - look_back - 1):
        X.append(features[i:(i + look_back)])
        y.append(labels[i + look_back]) # Nhãn của tháng tiếp theo ngay sau cửa sổ
        
    X = np.array(X, dtype=np.float32)
    y = np.array(y, dtype=np.int32)
    
    # Tự động tạo cấu trúc thư mục nếu chưa có
    os.makedirs('data/train', exist_ok=True)
    os.makedirs('data/test', exist_ok=True)
    
    # Chia tập dữ liệu thành Train (80%) và Test (20%) theo mạch thời gian
    train_size = int(len(X) * 0.8)
    X_train, X_test = X[:train_size], X[train_size:]
    y_train, y_test = y[:train_size], y[train_size:]
    
    # Lưu dữ liệu dạng nhị phân Numpy
    np.save('data/train/X_train.npy', X_train)
    np.save('data/test/X_test.npy', X_test)
    np.save('data/train/y_train.npy', y_train)
    np.save('data/test/y_test.npy', y_test)
    
    print(f"--- TIỀN XỬ LÝ HOÀN TẤT ---")
    print(f"Kích thước tập X_train (Số mẫu, Cửa sổ nhìn lại, Số tính năng): {X_train.shape}")
    print(f"Kích thước tập y_train: {y_train.shape}")

if __name__ == "__main__":
    # Chạy tiền xử lý với file dữ liệu 10 năm, cấu hình nhìn lại 3 tháng quá khứ
    preprocess_data('data/vietnam_cpi_10years_labeled.csv', look_back=3)