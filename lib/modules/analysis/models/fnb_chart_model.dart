class FnbChartPoint {
  final String label;
  final double value;

  FnbChartPoint({required this.label, required this.value});

  factory FnbChartPoint.fromJson(Map<String, dynamic> json) {
    return FnbChartPoint(
      label: json['label']?.toString() ?? '',
      value: (json['value'] ?? 0.0).toDouble(),
    );
  }
}

class FnbFoodRankingItem {
  final String foodItemId;
  final String foodItemName;
  final int totalQty;
  final double totalRevenue;

  FnbFoodRankingItem({
    required this.foodItemId,
    required this.foodItemName,
    required this.totalQty,
    required this.totalRevenue,
  });

  factory FnbFoodRankingItem.fromJson(Map<String, dynamic> json) {
    return FnbFoodRankingItem(
      foodItemId: json['foodItemId'] ?? '',
      foodItemName: json['foodItemName'] ?? '',
      totalQty: json['totalQty'] ?? 0,
      totalRevenue: (json['totalRevenue'] ?? 0.0).toDouble(),
    );
  }
}

class FnbChartsModel {
  final Map<String, List<FnbChartPoint>> revenueCharts;
  final Map<String, List<FnbFoodRankingItem>> foodRankings;

  FnbChartsModel({required this.revenueCharts, required this.foodRankings});

  factory FnbChartsModel.fromJson(Map<String, dynamic> json) {
    final Map<String, List<FnbChartPoint>> revMap = {};
    final Map<String, List<FnbFoodRankingItem>> rankMap = {};

    if (json['revenue_charts'] is Map) {
      (json['revenue_charts'] as Map).forEach((key, val) {
        if (val is List) {
          revMap[key] = val.map((e) => FnbChartPoint.fromJson(e)).toList();
        }
      });
    }

    if (json['food_rankings'] is Map) {
      (json['food_rankings'] as Map).forEach((key, val) {
        if (val is List) {
          rankMap[key] = val.map((e) => FnbFoodRankingItem.fromJson(e)).toList();
        }
      });
    }

    return FnbChartsModel(revenueCharts: revMap, foodRankings: rankMap);
  }
}
