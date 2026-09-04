FROM python:3.11-slim

# Cài đặt môi trường làm việc
WORKDIR /app

# Biến môi trường ngăn Python ghi file .pyc và buffer output log
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Cài đặt system dependencies cơ bản
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Copy file requirements và cài đặt python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy toàn bộ mã nguồn vào container
COPY . .

# Mặc định chạy Uvicorn API Server
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]

