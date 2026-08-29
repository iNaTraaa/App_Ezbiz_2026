import 'package:get/get.dart';

class FoodItem {
  final String id;
  final String name;
  final double price;
  final String category;
  final String description;
  final String? imageUrl;
  final RxBool isAvailable;

  FoodItem({
    required this.id,
    required this.name,
    required this.price,
    required this.category,
    this.description = "",
    this.imageUrl,
    required bool isAvailable,
  }) : isAvailable = isAvailable.obs;

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    return FoodItem(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      category: json['category'] ?? '',
      description: json['description'] ?? '',
      imageUrl: json['imageUrl'],
      isAvailable: json['isAvailable'] ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'price': price,
      'category': category,
      'description': description,
      'imageUrl': imageUrl,
      'isAvailable': isAvailable.value,
    };
  }
}
