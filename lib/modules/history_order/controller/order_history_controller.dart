import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/services/order_service.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';

class OrderHistoryController extends GetxController {
  // Lấy danh sách đơn hàng và trạng thái tải từ OrderController dùng chung
  RxList<OrderModel> get orders => Get.find<OrderController>().orders;
  RxBool get isLoading => Get.find<OrderController>().isLoading;

  // Bộ lọc hiện tại
  var selectedFilter = 'Tất cả'.obs;
  var searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    // Đảm bảo OrderController được khởi tạo
    if (!Get.isRegistered<OrderController>()) {
      Get.put(OrderController(), permanent: true);
    }
  }

  /// Gọi hàm này sau khi đăng nhập thành công để reload dữ liệu
  void reloadAfterLogin() {
    Get.find<OrderController>().fetchOrders();
  }

  //  Getter lọc danh sách đơn hàng
  List<OrderModel> get filteredOrders {
    DateTime now = DateTime.now();
    DateTime todayStart = DateTime(now.year, now.month, now.day);

    Iterable<OrderModel> tempOrders = orders;

    // Đưa tất cả về chữ thường và xóa khoảng trắng 2 đầu để dễ kiểm tra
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
    } else if (currentFilter.contains('30') ||
        currentFilter.contains('tháng')) {
      DateTime limitDate = todayStart.subtract(const Duration(days: 29));
      tempOrders = orders.where((o) =>
          o.createdAt.isAfter(limitDate) ||
          o.createdAt.isAtSameMomentAs(limitDate));
    } else if (currentFilter.contains('năm')) {
      DateTime yearStart = DateTime(now.year, 1, 1); 
      tempOrders = orders.where((o) =>
          o.createdAt.isAfter(yearStart) ||
          o.createdAt.isAtSameMomentAs(yearStart));
    }

    // Lọc theo từ khóa tìm kiếm
    if (searchQuery.value.isNotEmpty) {
      String query = searchQuery.value.toLowerCase();
      tempOrders = tempOrders.where((o) =>
          (o.orderCode ?? "").toLowerCase().contains(query) ||
          (o.customerId ?? "").toLowerCase().contains(query));
    }

    return tempOrders.toList();
  }

  // Tính tổng doanh thu của danh sách đã lọc (Chỉ tính đơn 'completed')
  double get totalFilteredSales {
    return filteredOrders
        .where((o) => o.status == 'completed')
        .fold(0.0, (currentSum, item) => currentSum + item.totalAmount);
  }

  // Getter hỗ trợ màn hình chính (BodyMainPage)
  double get todaySale {
    DateTime now = DateTime.now();
    return orders.where((order) {
      return order.status == 'completed' &&
          order.createdAt.day == now.day &&
          order.createdAt.month == now.month &&
          order.createdAt.year == now.year;
    }).fold(0.0, (currentSum, item) => currentSum + item.totalAmount);
  }

  // Cập nhật trạng thái đơn hàng sang 'completed' (Đã thanh toán)
  Future<void> markOrderAsPaid(String docId) async {
    try {
      final success = await OrderService.updateOrderStatus(docId, 'completed');
      if (success) {
        await Get.find<OrderController>().fetchOrders();
        Get.snackbar(
          "Thành công",
          "Đã cập nhật trạng thái đơn hàng thành Đã thanh toán.",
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
    }
  }

  // Cập nhật trạng thái đơn hàng sang cancelled
  Future<void> cancelOrder(String docId) async {
    try {
      final success = await OrderService.updateOrderStatus(docId, 'cancelled');
      if (success) {
        await Get.find<OrderController>().fetchOrders();
        Get.snackbar(
          "Thành công",
          "Đã cập nhật trạng thái đơn hàng thành Đã hủy.",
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
    }
  }

  // Xóa đơn hàng vĩnh viễn khỏi FastAPI
  Future<void> deleteOrder(String docId) async {
    try {
      final success = await OrderService.deleteOrder(docId);
      if (success) {
        await Get.find<OrderController>().fetchOrders();
        Get.snackbar(
          "Thành công",
          "Đã xóa đơn hàng vĩnh viễn khỏi hệ thống.",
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
    }
  }
}
