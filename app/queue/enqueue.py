import typing
from arq import create_pool
from arq.connections import ArqRedis
from app.queue.settings import arq_redis_settings

_redis_pool: typing.Optional[ArqRedis] = None


async def get_arq_pool() -> ArqRedis:
    global _redis_pool
    if _redis_pool is None:
        _redis_pool = await create_pool(arq_redis_settings)
    return _redis_pool


async def close_arq_pool():
    global _redis_pool
    if _redis_pool is not None:
        await _redis_pool.close()
        _redis_pool = None


async def enqueue_job(function_name: str, *args, **kwargs):
    try:
        pool = await get_arq_pool()
        job = await pool.enqueue_job(function_name, *args, **kwargs)
        print(f"ARQ Queue: Đã đẩy job '{function_name}' vào hàng đợi (Job ID: {job.job_id if job else 'N/A'})")
        return job
    except Exception as e:
        print(f"ARQ Queue: Lỗi khi enqueue job '{function_name}': {e}")
        raise e

