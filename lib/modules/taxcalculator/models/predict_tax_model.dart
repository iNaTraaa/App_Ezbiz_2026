class PredictTaxModel {
  final String shopId;
  final double doanhThuShopNamNay;
  final double doanhThuFnbNamNay;
  final double tongDoanhThuNamNay;
  final String updatedAt;

  PredictTaxModel({
    required this.shopId,
    required this.doanhThuShopNamNay,
    required this.doanhThuFnbNamNay,
    required this.tongDoanhThuNamNay,
    required this.updatedAt,
  });

  factory PredictTaxModel.fromJson(Map<String, dynamic> json) {
    return PredictTaxModel(
      shopId: json['shop_id'] ?? '',
      doanhThuShopNamNay: (json['doanh_thu_shop_nam_nay'] as num?)?.toDouble() ?? 0.0,
      doanhThuFnbNamNay: (json['doanh_thu_fnb_nam_nay'] as num?)?.toDouble() ?? 0.0,
      tongDoanhThuNamNay: (json['tong_doanh_thu_nam_nay'] as num?)?.toDouble() ?? 0.0,
      updatedAt: json['updated_at'] ?? '',
    );
  }
}

