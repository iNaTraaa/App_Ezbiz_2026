# model_evaluation.py
import numpy as np
import tensorflow as tf
from sklearn.metrics import classification_report, confusion_matrix

def evaluate_model(model_path='model/models_best/best_gru_retail_model.keras', 
                   X_test_path='data/test/X_test.npy', 
                   y_test_path='data/test/y_test.npy'):
    
    print("\n" + "="*20 + " ĐÁNH GIÁ MÔ HÌNH " + "="*20)
    
    # Load mô hình và dữ liệu
    model = tf.keras.models.load_model(model_path)
    X_test = np.load(X_test_path)
    y_test = np.load(y_test_path)
    
    # Dự đoán
    y_pred_probs = model.predict(X_test, verbose=0)
    y_pred = np.argmax(y_pred_probs, axis=1)
    
    # F1-Score
    print("\n" + "="*20 + " BÁO CÁO F1-SCORE CHI TIẾT " + "="*20)
    target_names = ['Xuống (-1)', 'Đi Ngang (0)', 'Lên (1)']
    print(classification_report(y_test, y_pred, target_names=target_names))
    
    # Ma trận nhầm lẫn
    print("="*22 + " MA TRẬN NHẦM LẪN " + "="*22)
    print(confusion_matrix(y_test, y_pred))
    print("="*60)
    
if __name__ == "__main__":
    evaluate_model()