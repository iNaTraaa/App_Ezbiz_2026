class OrderModel {
  String? id;
  String? orderCode;
  String? customerId;
  String? sellerId; // Trường mới thêm
  double totalAmount;
  String status;
  bool isPrinted; // Thêm trường này để quản lý in ấn sau này
  DateTime createdAt;

  OrderModel({
    this.id,
    this.orderCode,
    this.customerId,
    this.sellerId,
    required this.totalAmount,
    this.status = 'pending_confirmation',
    this.isPrinted = false,
    DateTime? createdAt,
  }) : this.createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'orderCode': orderCode,
        'customerId': customerId,
        'sellerId': sellerId, // Lưu vào Firestore
        'totalAmount': totalAmount,
        'status': status,
        'is_printed': isPrinted,
        'createdAt': createdAt,
      };
}
