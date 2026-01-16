import firebase_admin
from firebase_admin import credentials, firestore, messaging
from pathlib import Path


BASE_DIR = Path(__file__).resolve().parent.parent.parent
SERVICE_ACCOUNT_PATH = BASE_DIR / "serviceAccountKey.json"

if not firebase_admin._apps:
    if not SERVICE_ACCOUNT_PATH.exists():
        raise FileNotFoundError(f"⚠️ Không tìm thấy file key tại: {SERVICE_ACCOUNT_PATH}")
    
    cred = credentials.Certificate(str(SERVICE_ACCOUNT_PATH))
    firebase_admin.initialize_app(cred)

# Khai báo các biến để file transaction.py có thể gọi tới
db = firestore.client()
fcm = messaging