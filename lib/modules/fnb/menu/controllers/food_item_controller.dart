import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/fnb/menu/models/food_item_model.dart';
import 'package:ezbiz/modules/fnb/menu/services/food_item_service.dart';
import 'package:ezbiz/core/services/upload_service.dart';

class FoodItemController extends GetxController {
  final FoodItemService _service = FoodItemService();

  // Danh sách danh mục lọc và danh sách món ăn từ Backend
  final RxList<String> categories = <String>["Tất cả"].obs;
  final RxList<FoodItem> allItems = <FoodItem>[].obs;

  // Trạng thái loading
  var isLoading = false.obs;

  // Trạng thái bộ lọc hiện tại
  var selectedCategory = "Tất cả".obs;
  var searchQuery = "".obs;

  // Tập hợp các ID món ăn đang gửi yêu cầu cập nhật lên server để chống spam click
  final Set<String> _updatingItemIds = {};

  @override
  void onInit() {
    super.onInit();

    // Tự động load lại danh sách khi bộ lọc hoặc thanh tìm kiếm thay đổi
    ever(selectedCategory, (_) => loadData());
    ever(searchQuery, (_) => loadData());

    // Tự động khởi tạo giỏ hàng cho bàn khi chọn bàn mới để tránh thay đổi state trong build phase
    ever(selectedTable, (String table) {
      if (!tableCarts.containsKey(table)) {
        tableCarts[table] = <String, int>{}.obs;
      }
    });

    if (!tableCarts.containsKey(selectedTable.value)) {
      tableCarts[selectedTable.value] = <String, int>{}.obs;
    }

    // Gọi tải dữ liệu lần đầu, lấy cả danh sách categories và món ăn
    loadData(loadCats: true);
  }

  // Tải dữ liệu từ API
  Future<void> loadData({bool loadCats = false}) async {
    isLoading.value = true;
    try {
      if (loadCats) {
        final cats = await _service.fetchCategories();
        // Giữ lại "Tất cả" làm danh mục mặc định ở vị trí đầu tiên
        categories.assignAll(["Tất cả", ...cats]);
      }

      final items = await _service.fetchFoodItems(
        category: selectedCategory.value,
        query: searchQuery.value,
      );
      allItems.assignAll(items);
    } catch (e) {
      print("Lỗi loadData: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // Lấy các món ăn đã lọc theo điều kiện hiện tại
  List<FoodItem> get filteredItems {
    return allItems;
  }

  // Bật/tắt trạng thái Còn/Hết món nhanh qua PATCH (Áp dụng Optimistic UI và Khóa chống spam click)
  Future<void> toggleAvailability(FoodItem item) async {
    // Nếu đang trong tiến trình gửi API cho món ăn này, chặn click và báo cảnh báo
    if (_updatingItemIds.contains(item.id)) {
      if (!Get.isSnackbarOpen) {
        Get.snackbar(
          "Thông báo",
          "Bạn đang thao tác quá nhanh!",
          backgroundColor: Colors.redAccent,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          margin: const EdgeInsets.all(15),
          duration: const Duration(seconds: 1),
        );
      }
      return;
    }

    _updatingItemIds.add(item.id);

    final originalState = item.isAvailable.value;
    final nextState = !originalState;

    // Cập nhật giao diện lập tức (0ms delay)
    item.isAvailable.value = nextState;

    // Gọi API ngầm dưới nền
    final success = await _service.toggleAvailability(item.id, nextState);

    // Xóa khóa sau khi API có phản hồi
    _updatingItemIds.remove(item.id);

    // Nếu thất bại, khôi phục lại trạng thái ban đầu và báo lỗi
    if (!success) {
      item.isAvailable.value = originalState;
      Get.snackbar(
        "Lỗi cập nhật",
        "Không thể cập nhật trạng thái cho món '${item.name}'!",
        backgroundColor: Colors.amber.shade800,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
    }
  }

  // Thêm món ăn mới qua API POST (Có xử lý tải ảnh lên server)
  Future<bool> addNewFoodItem(String name, double price, String category,
      String description, File? imageFile) async {
    isLoading.value = true;
    try {
      String? imageUrl;
      if (imageFile != null) {
        imageUrl = await UploadService.uploadImage(imageFile);
      }

      final newItem = FoodItem(
        id: "",
        name: name,
        price: price,
        category: category,
        description: description,
        imageUrl: imageUrl,
        isAvailable: true,
      );

      final created = await _service.createFoodItem(newItem);
      if (created != null) {
        allItems.add(created);

        // Nếu danh mục mới chưa tồn tại trong danh sách categories, bổ sung vào bộ lọc
        if (!categories.contains(category)) {
          categories.add(category);
        }
        return true;
      }
      return false;
    } catch (e) {
      print("Lỗi addNewFoodItem: $e");
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Xoá món ăn khỏi thực đơn qua API DELETE
  Future<void> removeFoodItem(FoodItem item) async {
    isLoading.value = true;
    final success = await _service.deleteFoodItem(item.id);
    isLoading.value = false;

    if (success) {
      allItems.remove(item);
      Get.snackbar(
        "Thành công",
        "Đã xoá món '${item.name}' khỏi thực đơn",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
    } else {
      Get.snackbar(
        "Thất bại",
        "Không thể xoá món ăn. Vui lòng thử lại!",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
    }
  }

  // Thêm danh mục mới qua API
  Future<bool> addCategory(String name) async {
    isLoading.value = true;
    try {
      final success = await _service.createCategory(name);
      if (success) {
        // Tải lại danh sách danh mục mới từ server
        final cats = await _service.fetchCategories();
        categories.assignAll(["Tất cả", ...cats]);
        await loadFnbCategoriesData();
        return true;
      }
      return false;
    } catch (e) {
      print("Lỗi addCategory: $e");
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Quản lý danh mục F&B dạng Object [ { "id": "...", "name": "..." } ]
  final RxList<Map<String, dynamic>> fnbCategories = <Map<String, dynamic>>[].obs;
  // Đếm số lượng món: { "Món chính": 12, "Chưa phân loại": 2 }
  final RxMap<String, int> fnbCategoryCounts = <String, int>{}.obs;
  final RxBool isCategoriesDetailLoading = false.obs;

  // Tải toàn bộ danh mục và số lượng đếm tương ứng
  Future<void> loadFnbCategoriesData() async {
    isCategoriesDetailLoading.value = true;
    try {
      final list = await _service.fetchCategoriesList();
      final counts = await _service.fetchCategoryCounts();
      fnbCategories.assignAll(list);
      fnbCategoryCounts.assignAll(counts);
    } catch (e) {
      print("Lỗi loadFnbCategoriesData: $e");
    } finally {
      isCategoriesDetailLoading.value = false;
    }
  }

  // Đổi tên danh mục
  Future<bool> editCategory(String id, String newName) async {
    isLoading.value = true;
    try {
      final success = await _service.updateCategory(id, newName);
      if (success) {
        await loadFnbCategoriesData();
        // Cập nhật lại bộ lọc ở trang chủ
        final cats = await _service.fetchCategories();
        categories.assignAll(["Tất cả", ...cats]);
        return true;
      }
      return false;
    } catch (e) {
      print("Lỗi editCategory: $e");
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Xóa danh mục
  Future<bool> removeCategory(String id) async {
    isLoading.value = true;
    try {
      final success = await _service.deleteCategory(id);
      if (success) {
        await loadFnbCategoriesData();
        // Cập nhật lại bộ lọc ở trang chủ
        final cats = await _service.fetchCategories();
        categories.assignAll(["Tất cả", ...cats]);
        return true;
      }
      return false;
    } catch (e) {
      print("Lỗi removeCategory: $e");
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Cập nhật thông tin món ăn qua API PUT (Hỗ trợ cập nhật ảnh mới)
  Future<FoodItem?> updateFoodItemData(
    FoodItem item,
    String name,
    double price,
    String category,
    String description, {
    File? newImageFile,
  }) async {
    isLoading.value = true;
    try {
      String? imageUrl = item.imageUrl;
      if (newImageFile != null) {
        final uploaded = await UploadService.uploadImage(newImageFile);
        if (uploaded != null) {
          imageUrl = uploaded;
        }
      }

      final updateData = {
        "name": name,
        "price": price,
        "category": category,
        "description": description,
        "imageUrl": imageUrl,
      };
      final updated = await _service.updateFoodItem(item.id, updateData);
      if (updated != null) {
        // Cập nhật lại phần tử tương ứng trong danh sách local
        final index = allItems.indexWhere((element) => element.id == item.id);
        if (index != -1) {
          allItems[index] = updated;
        }
        
        // Nếu danh mục mới chưa tồn tại trong danh sách categories, bổ sung vào bộ lọc
        if (!categories.contains(category)) {
          categories.add(category);
        }
        return updated;
      }
      return null;
    } catch (e) {
      print("Lỗi updateFoodItemData: $e");
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // Xóa trực tiếp món ăn khỏi thực đơn qua API DELETE (Có trả về kết quả thành công/thất bại)
  Future<bool> deleteFoodItemDirectly(FoodItem item) async {
    final success = await _service.deleteFoodItem(item.id);
    if (success) {
      allItems.remove(item);
      // Cập nhật lại đếm số lượng món trong danh mục FnB
      await loadFnbCategoriesData();
      return true;
    }
    return false;
  }

  // --- HỆ THỐNG GIỎ HÀNG POS FNB CỤC BỘ THEO BÀN ---
  var selectedTable = "Bàn 1".obs;
  var servingMethod = "Tại bàn".obs; // "Tại bàn" hoặc "Mang về"
  
  // Bản đồ lưu giỏ hàng của từng bàn riêng biệt
  var tableCarts = <String, RxMap<String, int>>{}.obs;

  // Lấy giỏ hàng của bàn đang chọn hiện tại (được trả về động)
  RxMap<String, int> get cartItems {
    final table = selectedTable.value;
    if (!tableCarts.containsKey(table)) {
      tableCarts[table] = <String, int>{}.obs;
    }
    return tableCarts[table]!;
  }

  // Thêm món vào giỏ hàng của bàn hiện tại
  void addToCart(FoodItem item) {
    final cart = cartItems;
    if (cart.containsKey(item.id)) {
      cart[item.id] = cart[item.id]! + 1;
    } else {
      cart[item.id] = 1;
    }
    tableCarts.refresh();
  }

  // Giảm bớt món hoặc xóa khỏi giỏ hàng của bàn hiện tại
  void removeFromCart(FoodItem item) {
    final cart = cartItems;
    if (cart.containsKey(item.id)) {
      if (cart[item.id]! > 1) {
        cart[item.id] = cart[item.id]! - 1;
      } else {
        cart.remove(item.id);
      }
    }
    tableCarts.refresh();
  }

  // Cập nhật số lượng trực tiếp
  void updateCartQuantity(FoodItem item, int quantity) {
    final cart = cartItems;
    if (quantity <= 0) {
      cart.remove(item.id);
    } else {
      cart[item.id] = quantity;
    }
    tableCarts.refresh();
  }

  // Xóa sạch giỏ hàng của bàn hiện tại
  void clearCart() {
    cartItems.clear();
    tableCarts.refresh();
  }

  // Xóa giỏ hàng tạm thời của một bàn cụ thể
  void clearCartForTable(String table) {
    if (tableCarts.containsKey(table)) {
      tableCarts[table]?.clear();
      tableCarts.refresh();
    }
  }

  // Làm sạch toàn bộ giỏ hàng của tất cả các bàn
  void clearAllCarts() {
    tableCarts.clear();
    selectedTable.value = "Bàn 1";
    servingMethod.value = "Tại bàn";
  }

  // Lấy tổng số lượng món ăn trong giỏ của bàn hiện tại
  int get totalCartItemCount {
    return cartItems.values.fold(0, (sum, qty) => sum + qty);
  }

  // Lấy tổng số lượng món ăn cho một bàn cụ thể (dành cho giao diện sơ đồ bàn)
  int getCartItemCountForTable(String table) {
    if (!tableCarts.containsKey(table)) return 0;
    return tableCarts[table]!.values.fold(0, (sum, qty) => sum + qty);
  }

  // Lấy tổng số tiền trong giỏ hàng của bàn hiện tại
  double get totalCartAmount {
    double total = 0.0;
    cartItems.forEach((itemId, qty) {
      final item = allItems.firstWhereOrNull((element) => element.id == itemId);
      if (item != null) {
        total += item.price * qty;
      }
    });
    return total;
  }

  // Lấy tổng số tiền của một bàn cụ thể (dành cho giao diện sơ đồ bàn)
  double getCartTotalAmountForTable(String table) {
    if (!tableCarts.containsKey(table)) return 0.0;
    double total = 0.0;
    tableCarts[table]!.forEach((itemId, qty) {
      final item = allItems.firstWhereOrNull((element) => element.id == itemId);
      if (item != null) {
        total += item.price * qty;
      }
    });
    return total;
  }

  // Trả về danh sách các FoodItem đã chọn cùng số lượng của bàn hiện tại
  List<MapEntry<FoodItem, int>> get selectedFoodItems {
    List<MapEntry<FoodItem, int>> list = [];
    cartItems.forEach((itemId, qty) {
      final item = allItems.firstWhereOrNull((element) => element.id == itemId);
      if (item != null) {
        list.add(MapEntry(item, qty));
      }
    });
    return list;
  }

  // Gửi đơn hàng F&B lên Backend
  Future<Map<String, dynamic>?> submitOrder() async {
    isLoading.value = true;
    try {
      final table = selectedTable.value;
      final isTakeAway = servingMethod.value == "Mang về";
      final tableNo = isTakeAway ? "Mang về" : table;

      // Chuẩn bị danh sách món ăn theo schema của Backend
      final itemsPayload = selectedFoodItems.map((entry) {
        return {
          "foodItemId": entry.key.id,
          "foodItemName": entry.key.name,
          "quantity": entry.value,
          "price": entry.key.price,
          "note": "",
        };
      }).toList();

      if (itemsPayload.isEmpty) {
        return null;
      }

      final orderData = await _service.createFnbOrder(
        tableNo: tableNo,
        items: itemsPayload,
      );

      if (orderData != null) {
        clearCart();
        return orderData;
      }
      return null;
    } catch (e) {
      print("Lỗi submitOrder: $e");
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // Lấy chi tiết đơn hàng F&B từ Service
  Future<Map<String, dynamic>?> getOrderDetails(String orderId) async {
    isLoading.value = true;
    try {
      return await _service.getFnbOrderDetails(orderId);
    } catch (e) {
      print("Lỗi getOrderDetails: $e");
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // Cập nhật trạng thái đơn hàng F&B (ví dụ: hoàn thành thanh toán)
  Future<bool> updateOrderStatus(String orderId, String status) async {
    isLoading.value = true;
    try {
      return await _service.updateFnbOrderStatus(orderId, status);
    } catch (e) {
      print("Lỗi updateOrderStatus: $e");
      return false;
    } finally {
      isLoading.value = false;
    }
  }
}
