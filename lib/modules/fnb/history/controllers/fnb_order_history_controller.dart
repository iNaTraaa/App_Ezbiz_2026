import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:ezbiz/modules/analysis/services/fnb_analysis_service.dart';
import 'package:ezbiz/modules/analysis/models/fnb_performance_model.dart';
import '../models/fnb_order_model.dart';
import '../services/fnb_order_service.dart';

class FnbOrderHistoryController extends GetxController {
  final RxList<FnbOrderModel> orders = <FnbOrderModel>[].obs;
  final RxBool isLoading = false.obs;
  
  final FnbAnalysisService _analysisService = FnbAnalysisService();
  final RxDouble _todaySale = 0.0.obs;
  late final Function(Map<String, dynamic>) _wsListener;

  // Bộ lọc hiện tại
  var selectedFilter = 'Tất cả'.obs;
  var searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchOrders();
    _initWebSocketListener();
  }

  @override
  void onClose() {
    OrderController.wsListeners.remove(_wsListener);
    super.onClose();
  }

  void _initWebSocketListener() {
    _wsListener = (Map<String, dynamic> message) {
      final type = message['type'];
      final status = message['status'];

      // Nhận sự kiện đơn hàng F&B cập nhật để đồng bộ ngay lập tức
      if (type == 'fnb_order_completed' || 
          type == 'order_completed' || 
          status == 'completed' || 
          status == 'cancelled') {
        print(">>> [FnbOrderHistoryController] WebSocket nhận tin nhắn cập nhật, tải lại...");
        fetchOrders();
      }
    };
    OrderController.wsListeners.add(_wsListener);
  }

  Future<void> fetchOrders() async {
    isLoading.value = true;
    try {
      // Gọi song song cả fetchFnbOrders và fetchPerformance để tối ưu hóa thời gian phản hồi
      final results = await Future.wait([
        FnbOrderService.fetchFnbOrders(),
        _analysisService.fetchPerformance(),
      ]);

      final list = results[0] as List<FnbOrderModel>;
      final perf = results[1] as FnbPerformanceModel?;

      // Sắp xếp đơn hàng mới nhất lên đầu
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      orders.assignAll(list);

      if (perf != null) {
        _todaySale.value = perf.doanhThuHomNay.toDouble();
      } else {
        // Fallback tự tính toán offline từ danh sách đơn hàng nếu API phân tích lỗi/chậm
        _todaySale.value = _calculateTodaySaleOffline();
      }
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

  // Lấy doanh thu F&B của ngày hôm nay (từ API dashboard để giảm tải server)
  double get todaySale => _todaySale.value;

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
