from fastapi import WebSocket
from typing import Dict, List
import json

class ConnectionManager:
    def __init__(self):
        # Lưu các kết nối hoạt động theo seller_id: {seller_id: [WebSocket, ...]}
        self.active_connections: Dict[str, List[WebSocket]] = {}

    async def connect(self, websocket: WebSocket, seller_id: str):
        await websocket.accept()
        if seller_id not in self.active_connections:
            self.active_connections[seller_id] = []
        self.active_connections[seller_id].append(websocket)
        print(f"WebSocket: Shop {seller_id} đã kết nối thành công. Tổng kết nối: {len(self.active_connections[seller_id])}")

    def disconnect(self, websocket: WebSocket, seller_id: str):
        if seller_id in self.active_connections:
            if websocket in self.active_connections[seller_id]:
                self.active_connections[seller_id].remove(websocket)
                print(f"WebSocket: Shop {seller_id} đã ngắt kết nối.")
            if not self.active_connections[seller_id]:
                del self.active_connections[seller_id]

    async def send_personal_message(self, message: dict, websocket: WebSocket):
        await websocket.send_text(json.dumps(message))

    async def broadcast_to_seller(self, seller_id: str, message: dict):
        """
        Gửi tin nhắn tới tất cả các thiết bị/tab đang kết nối của một shop cụ thể.
        """
        if seller_id in self.active_connections:
            print(f"WebSocket: Đang broadcast tin nhắn tới Shop {seller_id}...")
            message_str = json.dumps(message)
            for connection in self.active_connections[seller_id]:
                try:
                    await connection.send_text(message_str)
                except Exception as e:
                    print(f"WebSocket: Lỗi khi gửi tin nhắn cho 1 kết nối: {e}")
                    # Sẽ tự động dọn dẹp khi ngắt kết nối hoặc lỗi

manager = ConnectionManager()
