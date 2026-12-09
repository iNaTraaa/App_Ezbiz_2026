class FnbOrderItem {
  final String foodItemId;
  final String foodItemName;
  final int quantity;
  final double price;
  final String note;

  FnbOrderItem({
    required this.foodItemId,
    required this.foodItemName,
    required this.quantity,
    required this.price,
    required this.note,
  });

  factory FnbOrderItem.fromJson(Map<String, dynamic> json) {
    return FnbOrderItem(
      foodItemId: json['foodItemId']?.toString() ?? '',
      foodItemName: json['foodItemName']?.toString() ?? '',
      quantity: json['quantity'] as int? ?? 0,
      price: (json['price'] ?? 0.0).toDouble(),
      note: json['note']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'foodItemId': foodItemId,
    'foodItemName': foodItemName,
    'quantity': quantity,
    'price': price,
    'note': note,
  };
}

class FnbOrderModel {
  final String id;
  final String orderCode;
  final String sellerId;
  final String customerId;
  final String tableNo;
  final List<FnbOrderItem> items;
  final String notes;
  final double totalAmount;
  final String status;
  final DateTime createdAt;
  final DateTime? confirmedAt;
  final DateTime? cancelledAt;
  final String? paymentMethod;
  final Map<String, dynamic>? paymentDetails;

  FnbOrderModel({
    required this.id,
    required this.orderCode,
    required this.sellerId,
    required this.customerId,
    required this.tableNo,
    required this.items,
    required this.notes,
    required this.totalAmount,
    required this.status,
    required this.createdAt,
    this.confirmedAt,
    this.cancelledAt,
    this.paymentMethod,
    this.paymentDetails,
  });

  factory FnbOrderModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is String) {
        String dateStr = val;
        if (!dateStr.endsWith('Z') && !dateStr.contains('+')) {
          dateStr += 'Z';
        }
        return DateTime.parse(dateStr).toLocal();
      }
      return DateTime.now();
    }

    DateTime? parseOptionalDate(dynamic val) {
      if (val == null) return null;
      if (val is String) {
        String dateStr = val;
        if (!dateStr.endsWith('Z') && !dateStr.contains('+')) {
          dateStr += 'Z';
        }
        return DateTime.parse(dateStr).toLocal();
      }
      return null;
    }

    return FnbOrderModel(
      id: json['id'] ?? json['_id'] ?? '',
      orderCode: json['orderCode'] ?? '',
      sellerId: json['sellerId'] ?? '',
      customerId: json['customerId'] ?? '',
      tableNo: json['tableNo'] ?? '',
      items: (json['items'] as List<dynamic>?)
              ?.map((e) => FnbOrderItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      notes: json['notes'] ?? '',
      totalAmount: (json['totalAmount'] ?? 0.0).toDouble(),
      status: json['status'] ?? 'pending_confirmation',
      createdAt: parseDate(json['createdAt']),
      confirmedAt: parseOptionalDate(json['confirmed_at']),
      cancelledAt: parseOptionalDate(json['cancelled_at']),
      paymentMethod: json['payment_method'],
      paymentDetails: json['payment_details'] is Map ? Map<String, dynamic>.from(json['payment_details']) : null,
    );
  }
}
