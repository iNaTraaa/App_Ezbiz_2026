class FnbPerformanceModel {
  final String shopId;
  final int doanhThuHomNay;
  final int doanhThuTuanNay;
  final int doanhThuThangNay;
  final int doanhThuNamNay;
  final int sanLuongHomNay;
  final int sanLuongTuanNay;
  final int sanLuongThangNay;
  final int sanLuongNamNay;
  final double growthRevenue1dPercent;
  final double growthRevenue7dPercent;
  final double growthRevenue30dPercent;
  final double growthRevenue365dPercent;
  final double growthVolume1dPercent;
  final double growthVolume7dPercent;
  final double growthVolume30dPercent;
  final double growthVolume365dPercent;

  FnbPerformanceModel({
    required this.shopId,
    required this.doanhThuHomNay,
    required this.doanhThuTuanNay,
    required this.doanhThuThangNay,
    required this.doanhThuNamNay,
    required this.sanLuongHomNay,
    required this.sanLuongTuanNay,
    required this.sanLuongThangNay,
    required this.sanLuongNamNay,
    required this.growthRevenue1dPercent,
    required this.growthRevenue7dPercent,
    required this.growthRevenue30dPercent,
    required this.growthRevenue365dPercent,
    required this.growthVolume1dPercent,
    required this.growthVolume7dPercent,
    required this.growthVolume30dPercent,
    required this.growthVolume365dPercent,
  });

  factory FnbPerformanceModel.fromJson(Map<String, dynamic> json) {
    return FnbPerformanceModel(
      shopId: json['shop_id'] ?? '',
      doanhThuHomNay: json['doanh_thu_hom_nay'] ?? 0,
      doanhThuTuanNay: json['doanh_thu_tuan_nay'] ?? 0,
      doanhThuThangNay: json['doanh_thu_thang_nay'] ?? 0,
      doanhThuNamNay: json['doanh_thu_nam_nay'] ?? 0,
      sanLuongHomNay: json['san_luong_hom_nay'] ?? 0,
      sanLuongTuanNay: json['san_luong_tuan_nay'] ?? 0,
      sanLuongThangNay: json['san_luong_thang_nay'] ?? 0,
      sanLuongNamNay: json['san_luong_nam_nay'] ?? 0,
      growthRevenue1dPercent: (json['growth_revenue_1d_percent'] as num?)?.toDouble() ?? 0.0,
      growthRevenue7dPercent: (json['growth_revenue_7d_percent'] as num?)?.toDouble() ?? 0.0,
      growthRevenue30dPercent: (json['growth_revenue_30d_percent'] as num?)?.toDouble() ?? 0.0,
      growthRevenue365dPercent: (json['growth_revenue_365d_percent'] as num?)?.toDouble() ?? 0.0,
      growthVolume1dPercent: (json['growth_volume_1d_percent'] as num?)?.toDouble() ?? 0.0,
      growthVolume7dPercent: (json['growth_volume_7d_percent'] as num?)?.toDouble() ?? 0.0,
      growthVolume30dPercent: (json['growth_volume_30d_percent'] as num?)?.toDouble() ?? 0.0,
      growthVolume365dPercent: (json['growth_volume_365d_percent'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
