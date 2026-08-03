import os
import json
import firebase_admin
from firebase_admin import credentials, firestore
from pathlib import Path
from datetime import datetime
import time

# Định nghĩa đường dẫn
BASE_DIR = Path(__file__).resolve().parent.parent.parent
SERVICE_ACCOUNT_PATH = BASE_DIR / "serviceAccountKey.json"
BACKUP_DIR = BASE_DIR / "backup"

# Tạo thư mục backup nếu chưa có
BACKUP_DIR.mkdir(exist_ok=True)

# Khởi tạo Firebase Admin
if not firebase_admin._apps:
    if not SERVICE_ACCOUNT_PATH.exists():
        raise FileNotFoundError(f"Không tìm thấy file key tại: {SERVICE_ACCOUNT_PATH}")
    cred = credentials.Certificate(str(SERVICE_ACCOUNT_PATH))
    firebase_admin.initialize_app(cred)

db = firestore.client()

def serialize_value(val):
    """
    Chuyển đổi các định dạng đặc biệt của Firestore sang dạng lưu được trong JSON.
    """
    if isinstance(val, datetime):
        return val.isoformat()
    elif hasattr(val, 'value') and isinstance(val.value, datetime):
        return val.value.isoformat()
    elif isinstance(val, dict):
        return {k: serialize_value(v) for k, v in val.items()}
    elif isinstance(val, list):
        return [serialize_value(item) for item in val]
    elif hasattr(val, 'id'):
        return f"__ref__:{val.path}"
    return val

def download_collection(collection_ref):
    """
    Tải toàn bộ tài liệu trong một collection thông thường
    """
    print(f"Downloading collection: {collection_ref.id} ...")
    docs = list(collection_ref.stream())
    data_map = {}
    for doc in docs:
        doc_data = doc.to_dict()
        serialized = serialize_value(doc_data)
        serialized["_id"] = doc.id
        data_map[doc.id] = {
            "data": serialized,
            "subcollections": {}
        }
    return data_map

def main():
    backup_data = {}
    
    # 1. Tải các root collection thông thường (không có subcollection)
    flat_collections = [
        "orders",
        "sepay_transactions",
        "shop_dashboards",
        "product_compare_prices",
        "product_recommendations",
        "analysis_summaries"
    ]
    
    for col_name in flat_collections:
        try:
            col_ref = db.collection(col_name)
            backup_data[col_name] = download_collection(col_ref)
        except Exception as e:
            print(f"Error backing up {col_name}: {e}")
            
    # 2. Tải riêng collection 'users' và các subcollection của nó (inventory, transactions, suppliers, chat_sessions)
    print("Downloading collection: users ...")
    try:
        users_ref = db.collection("users")
        users_docs = list(users_ref.stream())
        backup_data["users"] = {}
        
        for user_doc in users_docs:
            uid = user_doc.id
            user_data = user_doc.to_dict()
            serialized_user = serialize_value(user_data)
            serialized_user["_id"] = uid
            
            backup_data["users"][uid] = {
                "data": serialized_user,
                "subcollections": {}
            }
            
            # Tải subcollections xác định trước để tránh gọi doc.collections() gây Quota Exceeded 429
            sub_colls = ["inventory", "transactions", "suppliers", "chat_sessions"]
            user_doc_ref = users_ref.document(uid)
            
            for sub_name in sub_colls:
                sub_ref = user_doc_ref.collection(sub_name)
                sub_docs = list(sub_ref.stream())
                
                if sub_docs:
                    backup_data["users"][uid]["subcollections"][sub_name] = {}
                    print(f"  -> user {uid} : downloading subcollection '{sub_name}' ({len(sub_docs)} docs)")
                    
                    for sub_doc in sub_docs:
                        sub_data = sub_doc.to_dict()
                        serialized_sub = serialize_value(sub_data)
                        serialized_sub["_id"] = sub_doc.id
                        
                        backup_data["users"][uid]["subcollections"][sub_name][sub_doc.id] = {
                            "data": serialized_sub,
                            "subcollections": {}
                        }
                        
                        # Riêng chat_sessions có thể có subcollection là messages
                        if sub_name == "chat_sessions":
                            msg_ref = sub_ref.document(sub_doc.id).collection("messages")
                            msg_docs = list(msg_ref.stream())
                            if msg_docs:
                                backup_data["users"][uid]["subcollections"][sub_name][sub_doc.id]["subcollections"]["messages"] = {}
                                for msg_doc in msg_docs:
                                    msg_data = msg_doc.to_dict()
                                    serialized_msg = serialize_value(msg_data)
                                    serialized_msg["_id"] = msg_doc.id
                                    
                                    backup_data["users"][uid]["subcollections"][sub_name][sub_doc.id]["subcollections"]["messages"][msg_doc.id] = {
                                        "data": serialized_msg,
                                        "subcollections": {}
                                    }
            # Tránh spam API quá nhanh
            time.sleep(0.05)
            
    except Exception as e:
        print(f"Error backing up users: {e}")
        
    # Ghi ra file JSON backup
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    backup_file = BACKUP_DIR / f"firestore_backup_{timestamp}.json"
    
    with open(backup_file, "w", encoding="utf-8") as f:
        json.dump(backup_data, f, ensure_ascii=False, indent=2)
        
    print("\n==================================================")
    print(f"SUCCESS: Firestore backup completed!")
    print(f"File saved at: {backup_file}")
    print(f"File size: {os.path.getsize(backup_file)} bytes")
    print("==================================================")

if __name__ == "__main__":
    main()
