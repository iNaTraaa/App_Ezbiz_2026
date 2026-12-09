class SubscriptionPlanModel {
  final String id;
  final String planId;
  final String name;
  final double price;
  final int durationMonths;
  final String description;
  final List<String> features;
  final bool isPopular;
  final int order;
  final bool isActive;
  final bool isDeleted;

  SubscriptionPlanModel({
    required this.id,
    required this.planId,
    required this.name,
    required this.price,
    required this.durationMonths,
    required this.description,
    required this.features,
    required this.isPopular,
    required this.order,
    this.isActive = true,
    this.isDeleted = false,
  });

  factory SubscriptionPlanModel.fromJson(Map<String, dynamic> json) {
    var rawFeatures = json['features'];
    List<String> parsedFeatures = [];
    if (rawFeatures is List) {
      parsedFeatures = rawFeatures.map((e) => e.toString()).toList();
    }

    return SubscriptionPlanModel(
      id: json['id'] ?? json['_id'] ?? '',
      planId: json['planId'] ?? '',
      name: json['name'] ?? '',
      price: (json['price'] != null) ? (json['price'] as num).toDouble() : 0.0,
      durationMonths: json['durationMonths'] ?? 0,
      description: json['description'] ?? '',
      features: parsedFeatures,
      isPopular: json['isPopular'] ?? false,
      order: json['order'] ?? 0,
      isActive: json['isActive'] ?? true,
      isDeleted: json['isDeleted'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'planId': planId,
      'name': name,
      'price': price,
      'durationMonths': durationMonths,
      'description': description,
      'features': features,
      'isPopular': isPopular,
      'order': order,
      'isActive': isActive,
      'isDeleted': isDeleted,
    };
  }
}
