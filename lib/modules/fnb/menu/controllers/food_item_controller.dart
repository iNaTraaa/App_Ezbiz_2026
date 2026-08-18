import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/fnb/menu/models/food_item_model.dart';

class FoodItemController extends GetxController {
  // Danh sách các danh mục phân loại thực đơn
  final List<String> categories = ["Tất cả", "Phở", "Hủ tiếu / Bún", "Giải khát"];
  
  // Trạng thái lọc hiện tại
  var selectedCategory = "Tất cả".obs;
  var searchQuery = "".obs;
  
  // Danh sách các món ăn mẫu (Mock Data)
  final RxList<FoodItem> allItems = <FoodItem>[
    FoodItem(
      id: "1",
      name: "Phở bò đặc biệt",
      price: 55000,
      category: "Phở",
      imageUrl: "https://images.unsplash.com/photo-1582878826629-29b7ad1cdc43?w=500&auto=format&fit=crop&q=60",
      isAvailable: true,
    ),
    FoodItem(
      id: "2",
      name: "Phở gà ta xé",
      price: 45000,
      category: "Phở",
      imageUrl: "https://images.unsplash.com/photo-1547928576-a4a3323dce9a?w=500&auto=format&fit=crop&q=60",
      isAvailable: true,
    ),
    FoodItem(
      id: "3",
      name: "Phở tái lăn hành chẻ",
      price: 50000,
      category: "Phở",
      imageUrl: "https://images.unsplash.com/photo-1569718212165-3a8278d5f624?w=500&auto=format&fit=crop&q=60",
      isAvailable: false,
    ),
    FoodItem(
      id: "4",
      name: "Hủ tiếu Nam Vang khô",
      price: 45000,
      category: "Hủ tiếu / Bún",
      imageUrl: "https://images.unsplash.com/photo-1625398407796-82650a8c135f?w=500&auto=format&fit=crop&q=60",
      isAvailable: true,
    ),
    FoodItem(
      id: "5",
      name: "Bún bò Huế giò heo",
      price: 50000,
      category: "Hủ tiếu / Bún",
      imageUrl: "https://images.unsplash.com/photo-1552611052-33e04de081de?w=500&auto=format&fit=crop&q=60",
      isAvailable: true,
    ),
    FoodItem(
      id: "6",
      name: "Cà phê sữa đá Sài Gòn",
      price: 20000,
      category: "Giải khát",
      imageUrl: "https://images.unsplash.com/photo-1517701604599-bb29b565090c?w=500&auto=format&fit=crop&q=60",
      isAvailable: true,
    ),
    FoodItem(
      id: "7",
      name: "Trà đá sâm dứa",
      price: 5000,
      category: "Giải khát",
      imageUrl: "https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500&auto=format&fit=crop&q=60",
      isAvailable: true,
    ),
  ].obs;

  // Lọc món ăn dựa trên danh mục chọn và chuỗi tìm kiếm
  List<FoodItem> get filteredItems {
    return allItems.where((item) {
      final matchesCategory = selectedCategory.value == "Tất cả" || item.category == selectedCategory.value;
      final matchesSearch = item.name.toLowerCase().contains(searchQuery.value.toLowerCase());
      return matchesCategory && matchesSearch;
    }).toList();
  }

  // Chuyển đổi trạng thái Có/Hết món
  void toggleAvailability(FoodItem item) {
    item.isAvailable.value = !item.isAvailable.value;
    
    Get.snackbar(
      "Cập nhật thực đơn",
      "Đã chuyển '${item.name}' sang trạng thái ${item.isAvailable.value ? 'CÒN MÓN' : 'HẾT MÓN'}",
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: item.isAvailable.value ? Colors.green.withOpacity(0.9) : Colors.red.withOpacity(0.9),
      colorText: Colors.white,
      margin: const EdgeInsets.all(15),
      duration: const Duration(seconds: 2),
    );
  }

  // Thêm món ăn mới vào danh sách
  void addNewFoodItem(String name, double price, String category) {
    allItems.add(
      FoodItem(
        id: (allItems.length + 1).toString(),
        name: name,
        price: price,
        category: category,
        imageUrl: "https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=500&auto=format&fit=crop&q=60",
        isAvailable: true,
      ),
    );
  }
}
