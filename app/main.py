from fastapi import FastAPI
from app.auth.otp import router as otp_router
from app.payment.transaction import router as transaction_router
from fastapi.middleware.cors import CORSMiddleware
app = FastAPI(title="EzBiz Backend")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"], # Cho phép tất cả các nguồn (hoặc điền IP cụ thể của bạn)
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
# Kết nối các tính năng (Router) lại với nhau
# Prefix giúp bạn phân biệt: /auth/... và /transactions/...
app.include_router(otp_router, tags=["OTP Service"])
app.include_router(transaction_router, tags=["Notification Service"])

@app.get("/")
def root():
    return {"message": "EzBiz Backend is running with OTP and Transactions"}
if __name__ == "__main__":
    import uvicorn
    uvicorn.run("app.main:app", host="0.0.0.0", port=8000, reload=True)