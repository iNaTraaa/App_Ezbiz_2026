import os
from arq.connections import RedisSettings
from dotenv import load_dotenv

load_dotenv()

REDIS_HOST = os.getenv("REDIS_HOST", "localhost")
REDIS_PORT = int(os.getenv("REDIS_PORT", 6379))

arq_redis_settings = RedisSettings(
    host=REDIS_HOST,
    port=REDIS_PORT
)

