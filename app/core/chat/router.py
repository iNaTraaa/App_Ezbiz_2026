from fastapi import APIRouter, HTTPException, Depends
from app.core.database import chat_sessions_collection, messages_collection
from app.core.utils import get_seller_id
from datetime import datetime, timezone
from pydantic import BaseModel
from typing import List, Optional
from bson import ObjectId

router = APIRouter(prefix="/api/chat")

class ChatSessionSchema(BaseModel):
    id: Optional[str] = None
    title: str
    createdAt: str
    updatedAt: str
    status: int  # 0: active, 1: deleted

class MessageSchema(BaseModel):
    id: Optional[str] = None
    text: str
    isUser: bool
    timestamp: Optional[str] = None
    isHidden: int
    intent: Optional[str] = None

# Lấy danh sách session chat
@router.get("/sessions", response_model=List[ChatSessionSchema])
async def get_chat_sessions(seller_id: str = Depends(get_seller_id)):
    cursor = chat_sessions_collection.find({"sellerId": seller_id, "status": 0}).sort("updatedAt", -1).limit(5)
    sessions = await cursor.to_list(length=5)
    
    results = []
    for doc in sessions:
        results.append(ChatSessionSchema(
            id=str(doc["_id"]),
            title=doc.get("title", "Cuộc trò chuyện mới"),
            createdAt=doc.get("createdAt").isoformat() if isinstance(doc.get("createdAt"), datetime) else str(doc.get("createdAt")),
            updatedAt=doc.get("updatedAt").isoformat() if isinstance(doc.get("updatedAt"), datetime) else str(doc.get("updatedAt")),
            status=doc.get("status", 0)
        ))
    return results

# Lấy danh sách tin nhắn của 1 session
@router.get("/sessions/{session_id}/messages", response_model=List[MessageSchema])
async def get_session_messages(session_id: str, seller_id: str = Depends(get_seller_id)):
    # Xác minh session thuộc về seller hiện tại
    if not ObjectId.is_valid(session_id):
        raise HTTPException(status_code=400, detail="Mã phiên chat không hợp lệ")
        
    session = await chat_sessions_collection.find_one({"_id": ObjectId(session_id), "sellerId": seller_id})
    if not session:
        raise HTTPException(status_code=404, detail="Không tìm thấy phiên chat")

    cursor = messages_collection.find({"sessionId": session_id, "isHidden": 0}).sort("timestamp", 1)
    messages = await cursor.to_list(length=1000)
    
    results = []
    for doc in messages:
        results.append(MessageSchema(
            id=str(doc["_id"]),
            text=doc.get("text", ""),
            isUser=doc.get("isUser", True),
            timestamp=doc.get("timestamp").isoformat() if isinstance(doc.get("timestamp"), datetime) else str(doc.get("timestamp")),
            isHidden=doc.get("isHidden", 0),
            intent=doc.get("intent")
        ))
    return results

# Tạo session mới
@router.post("/sessions", response_model=ChatSessionSchema)
async def create_chat_session(seller_id: str = Depends(get_seller_id)):
    now = datetime.now(timezone.utc)
    doc = {
        "title": "Cuộc trò chuyện mới",
        "createdAt": now,
        "updatedAt": now,
        "status": 0,
        "sellerId": seller_id
    }
    result = await chat_sessions_collection.insert_one(doc)
    doc["id"] = str(result.inserted_id)
    return ChatSessionSchema(
        id=doc["id"],
        title=doc["title"],
        createdAt=doc["createdAt"].isoformat(),
        updatedAt=doc["updatedAt"].isoformat(),
        status=doc["status"]
    )

# Thêm tin nhắn mới vào session
@router.post("/sessions/{session_id}/messages")
async def add_session_message(session_id: str, msg: MessageSchema, seller_id: str = Depends(get_seller_id)):
    if not ObjectId.is_valid(session_id):
        raise HTTPException(status_code=400, detail="Mã phiên chat không hợp lệ")

    # Xác minh session thuộc về seller hiện tại
    session = await chat_sessions_collection.find_one({"_id": ObjectId(session_id), "sellerId": seller_id})
    if not session:
        raise HTTPException(status_code=404, detail="Không tìm thấy phiên chat")

    now = datetime.now(timezone.utc)
    doc = {
        "sessionId": session_id,
        "text": msg.text,
        "isUser": msg.isUser,
        "timestamp": now,
        "isHidden": msg.isHidden,
        "intent": msg.intent
    }
    result = await messages_collection.insert_one(doc)
    
    # Cập nhật thời gian updatedAt của phiên chat
    await chat_sessions_collection.update_one(
        {"_id": ObjectId(session_id)},
        {"$set": {"updatedAt": now}}
    )
    
    return {"status": "success", "message_id": str(result.inserted_id)}

# Cập nhật tiêu đề phiên chat (đổi tên khi bắt đầu hội thoại)
@router.put("/sessions/{session_id}")
async def update_chat_session(session_id: str, title: str, seller_id: str = Depends(get_seller_id)):
    if not ObjectId.is_valid(session_id):
        raise HTTPException(status_code=400, detail="Mã phiên chat không hợp lệ")

    # Xác minh session thuộc về seller hiện tại
    session = await chat_sessions_collection.find_one({"_id": ObjectId(session_id), "sellerId": seller_id})
    if not session:
        raise HTTPException(status_code=404, detail="Không tìm thấy phiên chat")

    await chat_sessions_collection.update_one(
        {"_id": ObjectId(session_id)},
        {"$set": {"title": title, "updatedAt": datetime.now(timezone.utc)}}
    )
    return {"status": "success"}

# Xóa mềm phiên chat
@router.delete("/sessions/{session_id}")
async def delete_chat_session(session_id: str, seller_id: str = Depends(get_seller_id)):
    if not ObjectId.is_valid(session_id):
        raise HTTPException(status_code=400, detail="Mã phiên chat không hợp lệ")

    # Xác minh session thuộc về seller hiện tại
    session = await chat_sessions_collection.find_one({"_id": ObjectId(session_id), "sellerId": seller_id})
    if not session:
        raise HTTPException(status_code=404, detail="Không tìm thấy phiên chat")

    await chat_sessions_collection.update_one(
        {"_id": ObjectId(session_id)},
        {"$set": {"status": 1, "updatedAt": datetime.now(timezone.utc)}}
    )
    return {"status": "success"}

# Ẩn tin nhắn (dùng khi hủy phản hồi dở dang)
@router.put("/sessions/{session_id}/messages/{message_id}/hide")
async def hide_session_message(session_id: str, message_id: str, seller_id: str = Depends(get_seller_id)):
    if not ObjectId.is_valid(session_id) or not ObjectId.is_valid(message_id):
        raise HTTPException(status_code=400, detail="Mã phiên hoặc mã tin nhắn không hợp lệ")

    # Xác minh session thuộc về seller hiện tại
    session = await chat_sessions_collection.find_one({"_id": ObjectId(session_id), "sellerId": seller_id})
    if not session:
        raise HTTPException(status_code=404, detail="Không tìm thấy phiên chat")

    await messages_collection.update_one(
        {"_id": ObjectId(message_id), "sessionId": session_id},
        {"$set": {"isHidden": 1}}
    )
    return {"status": "success"}
