<div align="center">

  ## EzBiz Backend - Ứng Dụng Hỗ Trợ Hộ Kinh Doanh Trong Buôn Bán Lẻ

  ![FastAPI](https://img.shields.io/badge/FastAPI-005571?style=for-the-badge&logo=fastapi) ![Python](https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white) ![MongoDB](https://img.shields.io/badge/MongoDB-47A248?style=for-the-badge&logo=mongodb&logoColor=white) ![Redis](https://img.shields.io/badge/Redis-DC382D?style=for-the-badge&logo=redis&logoColor=white) ![Docker](https://img.shields.io/badge/Docker-2496ED?style=for-the-badge&logo=docker&logoColor=white)

  **Hệ thống RESTful API, Real-time WebSocket, Phân tích dữ liệu & Trợ lý AI dành cho EzBiz**

</div>

---

##  Tính Năng Nổi Bật

-  **Quản lý Xác thực & Tài khoản**: Đăng ký, đăng nhập JWT, OTP qua Email/SMS, xác minh tài khoản ngân hàng liên kết.
-  **Quản lý Kho & Bán lẻ (POS)**: RESTful APIs quản lý sản phẩm, danh mục, đơn hàng, nhập/xuất kho, nhà cung cấp và tự động hủy đơn quá hạn.
-  **Quản lý F&B**: API sơ đồ bàn, menu món ăn/thức uống, gọi món real-time, tính tiền và phân tích hiệu suất bán hàng F&B.
-  **Trợ lý Thuế AI (Tax AI) & Phân tích thông minh**:
  - Tra cứu luật thuế, tư vấn thuế cho HKD dựa trên LangChain / LangGraph & OpenAI.
  - Phân tích giỏ hàng (Thuật toán Apriori) gợi ý bán kèm sản phẩm.
  - Dự đoán chỉ số thị trường CPI, dự đoán doanh thu và mức thuế HKD phải nộp (Mô hình ML: Scikit-Learn/TensorFlow).
  - Web Scraping Agent (Selenium) tự động thu thập và so sánh giá thị trường.
-  **Thanh toán & Ngân hàng**: Tự động sinh mã VietQR payment, webhook xử lý thông báo giao dịch và kiểm tra credit ngân hàng.
-  **Real-time & High Performance**: Kết nối WebSocket cập nhật thông tin tức thì, caching dữ liệu với Redis, lưu trữ dữ liệu bất đồng bộ với MongoDB Async (Motor).

---

##  Công Nghệ Sử Dụng (Tech Stack)

| Hạng mục | Công nghệ |
| --- | --- |
| **Framework Web** | FastAPI, Uvicorn |
| **Ngôn ngữ** | Python 3.11+ |
| **Cơ sở dữ liệu** | MongoDB (Motor / PyMongo), Firebase / Firestore |
| **Caching / In-Memory Store** | Redis |
| **AI / Machine Learning / LLM** | LangChain, LangGraph, OpenAI, Scikit-Learn, TensorFlow, Keras, Pandas, NumPy |
| **Crawler / Data Scraping** | Selenium, Undetected Chromedriver, BeautifulSoup |
| **Thanh toán & Tích hợp** | BankLookUp API, VietQR Generator |
| **Container & Triển khai** | Docker, Docker Compose |

---

##  Cấu Trúc Thư Mục

```text
BE_HKD_2025_2026/
├── app/                          # Mã nguồn chính của dịch vụ Backend
│   ├── agent_collect_data/       # Agent thu thập & cào dữ liệu giá cả thị trường (Selenium, BigQuery, MongoDB)
│   ├── analysis/                 # Các dịch vụ phân tích dữ liệu (Apriori, So sánh giá, Shop Performance, F&B Performance)
│   ├── auth/                     # Mô-đun xác thực mở rộng (OTP, Quên mật khẩu, Xác minh tài khoản ngân hàng)
│   ├── core/                     # Các dịch vụ nghiệp vụ cốt lõi (Core Business Services)
│   │   ├── auth/                 # Đăng nhập, phân quyền & mã hóa JWT
│   │   ├── categories/           # Quản lý danh mục sản phẩm bán lẻ
│   │   ├── chat/                 # Quản lý lịch sử trò chuyện Trợ lý Thuế AI
│   │   ├── fnb/                  # Quản lý mô-đun F&B (Món ăn, Đơn hàng F&B, Danh mục, Sơ đồ bàn)
│   │   ├── orders/               # Quản lý đơn hàng bán lẻ & Tự động hủy đơn quá hạn
│   │   ├── products/             # Quản lý danh mục sản phẩm & tồn kho
│   │   ├── suppliers/            # Quản lý nhà cung cấp & đối tác
│   │   ├── transactions/         # Quản lý giao dịch xuất/nhập kho
│   │   ├── uploads/              # Quản lý tải lên hình ảnh & tệp tin
│   │   ├── database.py           # Kết nối MongoDB (Motor) & Redis Async
│   │   ├── websocket.py          # Quản lý kết nối WebSocket Real-time
│   │   └── backup_firestore.py   # Đồng bộ & sao lưu dữ liệu lên Firebase Firestore
│   ├── long_term_ai/             # Hồ sơ AI cá nhân hóa người dùng (AI Profile)
│   ├── payment/                  # Dịch vụ thanh toán (Sinh mã VietQR, Xử lý webhook giao dịch)
│   ├── predict/                  # Mô hình Machine Learning dự đoán chỉ số CPI, Doanh thu & Mức thuế HKD
│   ├── retriever/                # Truy vấn dữ liệu đơn hàng theo Seller ID
│   ├── static/                   # Thư mục tài nguyên tĩnh
│   └── main.py                   # Điểm khởi chạy ứng dụng FastAPI (App Entry point)
├── backup/                       # Thư mục lưu trữ bản sao lưu dữ liệu
├── data/                         # Dữ liệu mẫu & Dữ liệu phục vụ huấn luyện mô hình ML
├── docs/                         # Tài liệu hướng dẫn & tài liệu API
├── model/                        # Các tệp mô hình Machine Learning đã huấn luyện (.pkl, .h5, v.v.)
├── docker-compose.yml            # Cấu hình khởi chạy Docker (MongoDB, Redis)
├── requirements.txt              # Danh sách các thư viện phụ thuộc Python
├── serviceAccountKey.json        # Cấu hình khóa dịch vụ Google Firebase
└── .env                          # Tệp cấu hình biến môi trường (API Keys, DB Credentials)
```

---

##  License

Dự án thuộc bản quyền của **EzBiz Team**.

