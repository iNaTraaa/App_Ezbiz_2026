from fastapi import FastAPI
from app.auth.routes import router as auth_router
from app.database import check_db_connection

app = FastAPI()

@app.on_event("startup")
async def startup_db_client():
    await check_db_connection()

app.include_router(auth_router, prefix="/api/auth", tags=["Authentication"])

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("app.main:app", host="0.0.0.0", port=8000, reload=True)