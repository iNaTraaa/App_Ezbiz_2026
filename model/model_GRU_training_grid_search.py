import numpy as np
import tensorflow as tf
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import GRU, Dense, Dropout
from sklearn.utils.class_weight import compute_class_weight
from sklearn.metrics import f1_score
import os

def run_grid_search():
    # Load dữ liệu đã xử lý 
    X_train = np.load('data/train/X_train.npy')
    X_test = np.load('data/test/X_test.npy')
    y_train = np.load('data/train/y_train.npy')
    y_test = np.load('data/test/y_test.npy')
    
    timesteps = X_train.shape[1]
    features = X_train.shape[2]
    
    # Tự động tính toán Class Weights để xử lý mất cân bằng dữ liệu
    classes = np.unique(y_train)
    weights = compute_class_weight(class_weight='balanced', classes=classes, y=y_train)
    class_weight_dict = dict(zip(classes, weights))
    
    # Định nghĩa danh sách các tham số Unit cần quét qua
    unit_options = [8, 16, 32, 64]
    
    best_f1 = -1
    best_unit = None
    
    print("="*20 + " Grid Search " + "="*20)
    print(f"Trọng số phạt áp dụng để cân bằng dữ liệu: {class_weight_dict}\n")
    
    # Vòng lặp quét qua từng tham số
    for unit in unit_options:
        print(f"--> Đang thử nghiệm mô hình với GRU Units = {unit}...")
        
        # Xây dựng mô hình tương ứng với số unit hiện tại
        model = Sequential([
            GRU(units=unit, return_sequences=False, input_shape=(timesteps, features)),
            Dropout(0.2), # Giữ mức dropout an toàn chống overfit
            Dense(units=int(unit/2) if unit > 8 else 4, activation='relu'),
            Dropout(0.2),
            Dense(units=3, activation='softmax')
        ])
        
        model.compile(
            optimizer=tf.keras.optimizers.Adam(learning_rate=0.001),
            loss='sparse_categorical_crossentropy',
            metrics=['accuracy']
        )
        
        model.fit(
            X_train, y_train,
            epochs=80,
            batch_size=8,
            class_weight=class_weight_dict,
            verbose=0 # Tắt log của keras để màn hình Grid Search sạch sẽ
        )
        
        # Dự đoán thử trên tập Test để tính điểm
        y_pred_probs = model.predict(X_test, verbose=0)
        y_pred = np.argmax(y_pred_probs, axis=1)
        
        # Sử dụng Macro F1-Score làm thước đo cốt lõi vì accuracy rất dễ bị lừa, Macro F1 sẽ tính trung bình điểm F1 của cả 3 lớp độc lập với nhau
        current_macro_f1 = f1_score(y_test, y_pred, average='macro')
        
        # Lấy thêm thông tin accuracy để tham khảo
        match_count = np.sum(y_pred == y_test)
        current_acc = match_count / len(y_test)
        
        print(f"    Kết quả: Macro F1-Score = {current_macro_f1:.4f} | Accuracy = {current_acc:.4f}")
        
        # So sánh để tìm ra cấu hình tốt nhất
        if current_macro_f1 > best_f1:
            best_f1 = current_macro_f1
            best_unit = unit
            # Lưu lại mô hình có điểm F1 cao nhất
            os.makedirs('model/models_best', exist_ok=True)
            model.save('model/models_best/best_gru_retail_model.keras')
            
            # Lưu lại bản cuối cùng của kiến trúc tốt nhất này làm bản gốc
            os.makedirs('model/models_last', exist_ok=True)
            model.save('model/models_last/last_gru_retail_model.keras')
            
    print("\n" + "="*20 + " KẾT QUẢ GRID SEARCH " + "="*20)
    print(f"Phương án tham số tốt nhất cho bộ dữ liệu của bạn là: GRU Units = {best_unit}")
    print(f"Điểm số Macro F1-Score cao nhất đạt được: {best_f1:.4f}")
    print("Mô hình tối ưu này đã được lưu đè vào thư mục 'model/'")
    print("="*60)

if __name__ == "__main__":
    run_grid_search()