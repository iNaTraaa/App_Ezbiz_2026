class InventoryTransaction {
  String id;
  String productId;
  String productName;
  String type; // Nhập hoặc xuất kho
  int quantity;
  double priceAtTime; // Giá của sản phẩm tại thời điểm xuất kho
  double totalValue; // Quantity x PriceAtTime
  DateTime timestamp;
  String note;
  int stockAfter;
  String? orderId;

  InventoryTransaction({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.priceAtTime,
    required this.totalValue,
    required this.timestamp,
    required this.note,
    required this.stockAfter,
    this.orderId,
  });

  // Chuyển dữ liệu để lưu
  Map<String, dynamic> toMap() {
    return {
      'productId': productId,
      'productName': productName,
      'type': type,
      'quantity': quantity,
      'stockAfter': stockAfter,
      'priceAtTime': priceAtTime,
      'totalValue': totalValue,
      'timestamp': timestamp,
      'note': note,
      'orderId': orderId,
    };
  }

  factory InventoryTransaction.fromMap(
      Map<String, dynamic> data, String docId) {
    DateTime parsedDate = DateTime.now();
    if (data['timestamp'] != null) {
      if (data['timestamp'] is String) {
        parsedDate = DateTime.parse(data['timestamp']);
      }
    }
    return InventoryTransaction(
      id: docId,
      productId: data['productId'] ?? '',
      productName: data['productName'] ?? '',
      type: data['type'] ?? 'import',
      quantity: data['quantity'] ?? 0,
      stockAfter: data['stockAfter'] ?? 0,
      priceAtTime: (data['priceAtTime'] ?? 0).toDouble(),
      totalValue: (data['totalValue'] ?? 0).toDouble(),
      timestamp: parsedDate,
      note: data['note'] ?? '',
      orderId: data['orderId'] ?? data['order_id'],
    );
  }
}
