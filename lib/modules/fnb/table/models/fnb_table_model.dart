class FnbTableActiveOrder {
  final String orderCode;
  final double totalAmount;
  final int itemCount;
  final DateTime createdAt;

  FnbTableActiveOrder({
    required this.orderCode,
    required this.totalAmount,
    required this.itemCount,
    required this.createdAt,
  });

  factory FnbTableActiveOrder.fromJson(Map<String, dynamic> json) {
    return FnbTableActiveOrder(
      orderCode: json['orderCode'] ?? '',
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      itemCount: json['itemCount'] ?? 0,
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt']) 
          : DateTime.now(),
    );
  }
}

class FnbTable {
  final String id;
  final String sellerId;
  final String name;
  final int seatCount;
  final int status; // 0: Trống, 1: Có khách, 2: Đặt trước
  final String? activeOrderId;
  final FnbTableActiveOrder? activeOrder;
  final String? parentTableId;
  final String? parentTableName;
  final List<String>? mergedTableNames;

  FnbTable({
    required this.id,
    required this.sellerId,
    required this.name,
    required this.seatCount,
    required this.status,
    this.activeOrderId,
    this.activeOrder,
    this.parentTableId,
    this.parentTableName,
    this.mergedTableNames,
  });

  factory FnbTable.fromJson(Map<String, dynamic> json) {
    return FnbTable(
      id: json['id'] ?? '',
      sellerId: json['sellerId'] ?? '',
      name: json['name'] ?? '',
      seatCount: json['seatCount'] ?? 4,
      status: json['status'] ?? 0,
      activeOrderId: json['activeOrderId'],
      activeOrder: json['activeOrder'] != null
          ? FnbTableActiveOrder.fromJson(json['activeOrder'])
          : null,
      parentTableId: json['parentTableId'],
      parentTableName: json['parentTableName'],
      mergedTableNames: json['mergedTableNames'] != null
          ? List<String>.from(json['mergedTableNames'])
          : null,
    );
  }

  // 🎯 Getter hỗ trợ phân loại trạng thái bàn nhanh
  bool get isEmpty => status == 0;
  bool get isOccupied => status == 1;
  bool get isReserved => status == 2;
  
  // Phân biệt Bàn bận chưa gọi món & Đã gọi món
  bool get isOccupiedNoOrder => status == 1 && activeOrderId == null;
  bool get isOccupiedWithOrder => status == 1 && activeOrderId != null;
  
  // Phân biệt Bàn chính & Bàn phụ ghép
  bool get isChildMergedTable => parentTableId != null && parentTableId!.isNotEmpty;
  bool get isParentMergedTable => mergedTableNames != null && mergedTableNames!.isNotEmpty;
}
