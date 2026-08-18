import 'package:get/get.dart';

class FoodItem {
  final String id;
  final String name;
  final double price;
  final String category;
  final String imageUrl;
  final RxBool isAvailable;

  FoodItem({
    required this.id,
    required this.name,
    required this.price,
    required this.category,
    required this.imageUrl,
    required bool isAvailable,
  }) : isAvailable = isAvailable.obs;
}
