from fastapi import APIRouter, Depends
from app.core.database import transactions_collection
from app.core.utils import get_seller_id
from datetime import datetime

router = APIRouter(prefix="/api/transactions")

@router.get("")
async def get_transactions(seller_id: str = Depends(get_seller_id)):
    cursor = transactions_collection.find({"userId": seller_id}).sort("timestamp", -1)
    results = await cursor.to_list(length=2000)
    transactions = []
    for doc in results:
        doc["id"] = str(doc["_id"])
        doc.pop("_id", None)
        if isinstance(doc.get("timestamp"), datetime):
            doc["timestamp"] = doc["timestamp"].isoformat()
        transactions.append(doc)
    return transactions
