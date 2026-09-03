
<div align="center">

  ## EzBiz - Ứng Dụng Hỗ Trợ Hộ Kinh Doanh Trong Buôn Bán Lẻ

  ![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white) ![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white) ![Python](https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white) ![MongoDB](https://img.shields.io/badge/MongoDB-47A248?style=for-the-badge&logo=mongodb&logoColor=white) ![Redis](https://img.shields.io/badge/Redis-DC382D?style=for-the-badge&logo=redis&logoColor=white) ![Docker](https://img.shields.io/badge/Docker-2496ED?style=for-the-badge&logo=docker&logoColor=white) ![Android](https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white) ![iOS Coming Soon](https://img.shields.io/badge/iOS-Coming_Soon-000000?style=for-the-badge&logo=apple&logoColor=white&labelColor=000000)

  **Giải pháp quản lý bán hàng, thu chi, và AI tra cứu luật dành cho Hộ Kinh Doanh**

</div>

---

##  Tính Năng Nổi Bật

-  **Quản lý bán hàng F&B / Bán lẻ**: Gọi món tại bàn, thanh toán, in hóa đơn.
-  **Trợ lý Thuế AI (Tax AI)**: Hỗ trợ kê khai thuế, tính thuế tự động cho HKD.
-  **Báo cáo thu chi & doanh thu**: Biểu đồ trực quan, theo dõi tình hình kinh doanh real-time.
-  **Kết nối máy in & thiết bị ngoại vi**: Hỗ trợ máy in POS, quét mã QR.

---

##  Công Nghệ Sử Dụng (Tech Stack)

| Hạng mục | Công nghệ |
| --- | --- |
| **Frontend** | Flutter, Dart |
| **Backend / AI Services** | Python |
| **Database** | MongoDB |
| **Caching / In-Memory Store** | Redis |
| **Nền tảng mục tiêu** | Android, IOS (Comming Soon) |

---

##  Cấu Trúc Thư Mục

```text
lib/
├── assets/                  # Tài nguyên tĩnh (Hình ảnh, Icons, Fonts, Configs)
├── core/                    # Thành phần cốt lõi dùng chung toàn ứng dụng
│   ├── constants/           # Hằng số (Màu sắc, Font chữ, API Endpoints, Styles)
│   ├── services/            # Dịch vụ hệ thống (Network API, Local Storage, Print Service)
│   ├── utils/               # Hàm tiện ích (Format tiền tệ, Đọc/Ghi dữ liệu, Validation)
│   └── widgets/             # Các UI Widget dùng chung (Custom Button, Dialog, Input Field)
├── modules/                 # Các mô-đun chức năng nghiệp vụ chính
│   ├── auth/                # Đăng nhập, Đăng ký & Quản lý phân quyền
│   ├── home/                # Trang chủ & Màn hình Dashboard tổng quan
│   ├── fnb/                 # Mô-đun Quản lý F&B (Nhà hàng / Quán cà phê / Quán ăn)
│   │   ├── table/           # Quản lý sơ đồ bàn & trạng thái bàn (Trống/Đang ăn)
│   │   ├── menu/            # Danh mục món ăn, đồ uống & tùy chọn (Topping/Option)
│   │   ├── checkout/        # Màn hình gọi món (POS), tính tiền & Thanh toán
│   │   ├── history/         # Lịch sử đơn hàng & In lại hóa đơn F&B
│   │   └── analysis/        # Phân tích báo cáo doanh thu riêng mảng F&B
│   ├── tax_ai/              # Trợ lý Thuế AI (Tư vấn & Kê khai thuế tự động)
│   ├── taxcalculator/       # Công cụ tính thuế HKD theo quy định pháp luật
│   ├── warehouse/           # Quản lý kho hàng & Danh mục sản phẩm
│   ├── inventory_warning/   # Cảnh báo tồn kho tối thiểu & Hạn sử dụng
│   ├── import_export/       # Quản lý nghiệp vụ Nhập kho & Xuất kho
│   ├── supplier/            # Quản lý thông tin Nhà cung cấp & Đối tác
│   ├── analysis/            # Báo cáo thống kê doanh thu & Phân tích kinh doanh tổng hợp
│   └── profile/             # Thông tin tài khoản, Cài đặt ứng dụng & Máy in
└── main.dart                # Điểm khởi chạy ứng dụng (App Entry point)
```

---

##  License

Dự án thuộc bản quyền của **EzBiz Team**.
