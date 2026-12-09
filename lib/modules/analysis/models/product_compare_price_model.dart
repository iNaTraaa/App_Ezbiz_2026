
class ProductComparePriceModel {
  final String id;
  final String productName;
  final String action;
  final double appVsMarket;
  final double currentAppPrice;
  final double fluctuation7d;
  final double marketPrice;
  final double suggestedPrice;
  final String reason;
  final DateTime? updatedAt;

  ProductComparePriceModel({
    required this.id,
    required this.productName,
    required this.action,
    required this.appVsMarket,
    required this.currentAppPrice,
    required this.fluctuation7d,
    required this.marketPrice,
    required this.suggestedPrice,
    required this.reason,
    this.updatedAt,
  });

  factory ProductComparePriceModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime? updatedDate;
    if (map['updated_at'] != null) {
      if (map['updated_at'] is String) {
        updatedDate = DateTime.tryParse(map['updated_at'] as String);
      } else if (map['updated_at'] is DateTime) {
        updatedDate = map['updated_at'] as DateTime;
      }
    }

    return ProductComparePriceModel(
      id: docId,
      productName: map['product_name'] as String? ?? '',
      action: map['action'] as String? ?? 'STABLE',
      appVsMarket: (map['app_vs_market'] as num?)?.toDouble() ?? 0.0,
      currentAppPrice: (map['current_app_price'] as num?)?.toDouble() ?? 0.0,
      fluctuation7d: (map['fluctuation_7d'] as num?)?.toDouble() ?? 0.0,
      marketPrice: (map['market_price'] as num?)?.toDouble() ?? 0.0,
      suggestedPrice: (map['suggested_price'] as num?)?.toDouble() ?? 0.0,
      reason: map['reason'] as String? ?? '',
      updatedAt: updatedDate,
    );
  }
}
