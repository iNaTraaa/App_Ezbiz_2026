import 'package:cloud_firestore/cloud_firestore.dart';

class OrderItem {
  String productId;
  String productName;
  int quantity;
  double price;

  OrderItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.price,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      productId: json['productId']?.toString() ?? '',
      productName: json['productName']?.toString() ?? '',
      quantity: json['quantity'] as int? ?? 0,
      price: (json['price'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'price': price,
  };
}

class OrderModel {
  String? id;
  String? orderCode;
  String? customerId;
  String? sellerId;
  List<OrderItem> items;
  double totalAmount;
  String status;
  bool isPrinted;
  DateTime createdAt;

  OrderModel({
    this.id,
    this.orderCode,
    this.customerId,
    this.sellerId,
    required this.items,
    required this.totalAmount,
    this.status = 'pending_confirmation',
    this.isPrinted = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory OrderModel.fromJson(Map<String, dynamic> json, {String? docId}) {
    DateTime parsedDate = DateTime.now();
    if (json['createdAt'] != null) {
      if (json['createdAt'] is String) {
        String dateStr = json['createdAt'];
        if (!dateStr.endsWith('Z') && !dateStr.contains('+')) {
          dateStr += 'Z';
        }
        parsedDate = DateTime.parse(dateStr).toLocal();
      } else if (json['createdAt'] is Timestamp) {
        parsedDate = (json['createdAt'] as Timestamp).toDate().toLocal();
      }
    }

    return OrderModel(
      id: docId ?? json['id'] ?? json['_id'],
      orderCode: json['orderCode'] as String?,
      customerId: json['customerId'] as String?,
      sellerId: json['sellerId'] as String?,
      items:
          (json['items'] as List<dynamic>?)
              ?.map((item) => OrderItem.fromJson(item as Map<String, dynamic>))
              .toList() ??
          [],
      totalAmount: (json['totalAmount'] ?? 0.0).toDouble(),
      status: json['status'] ?? 'pending_confirmation',
      isPrinted: json['is_printed'] ?? false,
      createdAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    'orderCode': orderCode,
    'customerId': customerId,
    'sellerId': sellerId,
    'items': items.map((e) => e.toJson()).toList(),
    'totalAmount': totalAmount,
    'status': status,
    'is_printed': isPrinted,
    'createdAt': createdAt.toIso8601String(),
  };
}
