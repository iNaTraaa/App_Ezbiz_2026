import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/fnb_order_model.dart';
import '../services/fnb_order_service.dart';

class FnbOrderHistoryController extends GetxController {
  final RxList<FnbOrderModel> orders = <FnbOrderModel>[].obs;
  final RxBool isLoading = false.obs;

  // Bộ lọc hiện tại
  var selectedFilter = 'Tất cả'.obs;
  var searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchOrders();
  }

  Future<void> fetchOrders() async {
    isLoading.value = true;
    try {
      final list = await FnbOrderService.fetchFnbOrders();
      // Sắp xếp đơn hàng mới nhất lên đầu
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      orders.assignAll(list);
    } catch (e) {
      print("Lỗi fetchOrders: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // Lọc danh sách đơn hàng F&B
  List<FnbOrderModel> get filteredOrders {
    DateTime now = DateTime.now();
    DateTime todayStart = DateTime(now.year, now.month, now.day);

    Iterable<FnbOrderModel> tempOrders = orders;
    String currentFilter = selectedFilter.value.toLowerCase().trim();

    if (currentFilter.contains('hôm nay')) {
      tempOrders = orders.where((o) =>
          o.createdAt.isAfter(todayStart) ||
          o.createdAt.isAtSameMomentAs(todayStart));
    } else if (currentFilter.contains('7')) {
      DateTime limitDate = todayStart.subtract(const Duration(days: 6));
      tempOrders = orders.where((o) =>
          o.createdAt.isAfter(limitDate) ||
          o.createdAt.isAtSameMomentAs(limitDate));
    } else if (currentFilter.contains('tháng')) {
      DateTime limitDate = todayStart.subtract(const Duration(days: 29));
      tempOrders = orders.where((o) =>
          o.createdAt.isAfter(limitDate) ||
          o.createdAt.isAtSameMomentAs(limitDate));
    }

    // Lọc theo từ khóa tìm kiếm (mã đơn, số bàn hoặc khách hàng)
    if (searchQuery.value.isNotEmpty) {
      String query = searchQuery.value.toLowerCase();
      tempOrders = tempOrders.where((o) =>
          o.orderCode.toLowerCase().contains(query) ||
          o.tableNo.toLowerCase().contains(query) ||
          o.customerId.toLowerCase().contains(query));
    }

    return tempOrders.toList();
  }

  // Tính tổng doanh thu F&B đã lọc (chỉ đơn completed)
  double get totalFilteredSales {
    return filteredOrders
        .where((o) => o.status == 'completed')
        .fold(0.0, (sum, item) => sum + item.totalAmount);
  }

  // Lấy doanh thu F&B của ngày hôm nay (chỉ tính đơn completed)
  double get todaySale {
    DateTime now = DateTime.now();
    return orders.where((order) {
      return order.status == 'completed' &&
          order.createdAt.day == now.day &&
          order.createdAt.month == now.month &&
          order.createdAt.year == now.year;
    }).fold(0.0, (currentSum, item) => currentSum + item.totalAmount);
  }

  // Cập nhật trạng thái sang Đã thanh toán
  Future<void> markOrderAsPaid(String orderId) async {
    try {
      isLoading.value = true;
      final success = await FnbOrderService.updateFnbOrderStatus(orderId, 'completed');
      if (success) {
        await fetchOrders();
        Get.snackbar(
          "Thành công",
          "Đã cập nhật trạng thái đơn thành Đã thanh toán.",
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
      } else {
        throw Exception("API trả về lỗi");
      }
    } catch (e) {
      Get.snackbar(
        "Lỗi",
        "Không thể cập nhật trạng thái: $e",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Cập nhật trạng thái sang Đã hủy
  Future<void> cancelOrder(String orderId) async {
    try {
      isLoading.value = true;
      final success = await FnbOrderService.updateFnbOrderStatus(orderId, 'cancelled');
      if (success) {
        await fetchOrders();
        Get.snackbar(
          "Thành công",
          "Đã cập nhật trạng thái đơn thành Đã hủy.",
          backgroundColor: Colors.orange,
          colorText: Colors.white,
        );
      } else {
        throw Exception("API trả về lỗi");
      }
    } catch (e) {
      Get.snackbar(
        "Lỗi",
        "Không thể cập nhật trạng thái: $e",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Xóa đơn hàng F&B
  Future<void> deleteOrder(String orderId) async {
    try {
      isLoading.value = true;
      final success = await FnbOrderService.deleteFnbOrder(orderId);
      if (success) {
        await fetchOrders();
        Get.snackbar(
          "Thành công",
          "Đã xóa đơn hàng khỏi hệ thống.",
          backgroundColor: Colors.blue,
          colorText: Colors.white,
        );
      } else {
        throw Exception("API trả về lỗi");
      }
    } catch (e) {
      Get.snackbar(
        "Lỗi",
        "Không thể xóa đơn hàng: $e",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }
}
