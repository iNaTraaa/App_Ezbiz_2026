class OrderModel {
  String? id;
  String? orderCode; // Ví dụ: EZ1234
  String? customerId;
  double totalAmount;
  String status; // 'pending_confirmation', 'completed', 'cancelled'
  DateTime createdAt;

  OrderModel({
    this.id,
    this.orderCode,
    this.customerId,
    required this.totalAmount,
    this.status = 'pending_confirmation', // Mặc định là chờ xác nhận
    DateTime? createdAt,
  }) : this.createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'orderCode': orderCode,
    'customerId': customerId,
    'totalAmount': totalAmount,
    'status': status,
    'createdAt': createdAt,
  };
}