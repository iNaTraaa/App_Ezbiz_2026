import json
import asyncio
from app.core.database import redis_client
from app.core.websocket import manager


async def redis_ws_bridge():
    """
    Subscriber lắng nghe Redis Pub/Sub channel 'ws_events:*'
    Mọi API process nhận tin nhắn qua Redis và broadcast tới client WebSocket thuộc RAM của mình.
    """
    print("WebSocket Bridge: Đã kích hoạt Redis Pub/Sub Subscriber...")
    pubsub = redis_client.pubsub()
    await pubsub.psubscribe("ws_events:*")
    
    try:
        async for message in pubsub.listen():
            if message.get("type") not in ("pmessage", "message"):
                continue
            channel = message.get("channel")
            if isinstance(channel, bytes):
                channel = channel.decode("utf-8")
            
            # Channel format: 'ws_events:{seller_id}'
            parts = channel.split(":", 1)
            if len(parts) < 2:
                continue
            seller_id = parts[1]
            
            data_raw = message.get("data")
            if isinstance(data_raw, bytes):
                data_raw = data_raw.decode("utf-8")
            
            try:
                data = json.loads(data_raw)
                await manager.broadcast_to_seller(seller_id, data)
            except Exception as json_err:
                print(f"WebSocket Bridge: Lỗi parse JSON: {json_err}")
    except asyncio.CancelledError:
        print("WebSocket Bridge: Đã dừng Redis Pub/Sub Subscriber.")
    except Exception as e:
        print(f"WebSocket Bridge: Lỗi trong Pub/Sub listener: {e}")

