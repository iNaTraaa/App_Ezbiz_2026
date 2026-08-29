import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/services/order_service.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:ezbiz/modules/analysis/services/analysis_service.dart';

class OrderHistoryController extends GetxController {
  // Lấy danh sách đơn hàng và trạng thái tải từ OrderController dùng chung
  RxList<OrderModel> get orders => Get.find<OrderController>().orders;
  RxBool get isLoading => Get.find<OrderController>().isLoading;

  final RxDouble _todaySale = 0.0.obs;
  late final Function(Map<String, dynamic>) _wsListener;

  // Bộ lọc hiện tại
  var selectedFilter = 'Tất cả'.obs;
  var searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    // Đảm bảo OrderController được khởi tạo
    if (!Get.isRegistered<OrderController>()) {
      Get.put(OrderController(), permanent: permanentRegisteredValue());
    }
    fetchPerformance();
    _initWebSocketListener();
  }

  bool permanentRegisteredValue() => true;

  @override
  void onClose() {
    OrderController.wsListeners.remove(_wsListener);
    super.onClose();
  }

  void _initWebSocketListener() {
    _wsListener = (Map<String, dynamic> message) {
      final type = message['type'];
      final status = message['status'];

      // Nhận sự kiện đơn hàng chung cập nhật để đồng bộ ngay lập tức
      if (type == 'order_completed' || 
          status == 'completed' || 
          status == 'cancelled') {
        print(">>> [OrderHistoryController] WebSocket nhận tin nhắn cập nhật, tải lại...");
        fetchPerformance();
      }
    };
    OrderController.wsListeners.add(_wsListener);
  }

  /// Gọi hàm này sau khi đăng nhập thành công để reload dữ liệu
  void reloadAfterLogin() {
    Get.find<OrderController>().fetchOrders();
    fetchPerformance();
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

  // Getter hỗ trợ màn hình chính (BodyMainPage) - Lấy từ API hiệu suất để giảm tải server
  double get todaySale => _todaySale.value;

  // Lấy dữ liệu hiệu suất cửa hàng từ API
  Future<void> fetchPerformance() async {
    try {
      final perfData = await AnalysisService.getShopPerformance();
      if (perfData != null) {
        _todaySale.value = (perfData['doanh_thu_hom_nay'] as num?)?.toDouble() ?? 0.0;
      } else {
        _todaySale.value = _calculateTodaySaleOffline();
      }
    } catch (e) {
      print("Lỗi lấy hiệu suất cửa hàng: $e");
      _todaySale.value = _calculateTodaySaleOffline();
    }
  }

  // Tính toán doanh thu hôm nay offline (fallback)
  double _calculateTodaySaleOffline() {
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
      final success = await Get.find<OrderController>().updateOrderStatus(docId, 'completed');
      if (success) {
        fetchPerformance();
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
      final success = await Get.find<OrderController>().updateOrderStatus(docId, 'cancelled');
      if (success) {
        fetchPerformance();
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
        fetchPerformance();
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
