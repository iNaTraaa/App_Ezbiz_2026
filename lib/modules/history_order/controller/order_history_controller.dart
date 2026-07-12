import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';

class OrderHistoryController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Lưu subscription để hủy khi logout
  StreamSubscription<QuerySnapshot>? _ordersSubscription;

  // Danh sách đơn hàng gốc từ Firebase
  var orders = <OrderModel>[].obs;

  // Trạng thái tải dữ liệu
  var isLoading = true.obs;

  // Bộ lọc hiện tại
  var selectedFilter = 'Tất cả'.obs;
  var searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    listenToOrders();
  }

  @override
  void onClose() {
    // Hủy listener khi controller bị xóa
    _ordersSubscription?.cancel();
    super.onClose();
  }

  /// Gọi hàm này sau khi đăng nhập thành công để reload dữ liệu
  void reloadAfterLogin() {
    // Hủy listener cũ nếu có
    _ordersSubscription?.cancel();
    // Xóa dữ liệu cũ
    orders.clear();
    // Lắng nghe lại với user mới
    listenToOrders();
  }

  // Lắng nghe dữ liệu Realtime từ Firestore (Giữ nguyên tên hàm)
  void listenToOrders() {
    String? currentUid = _auth.currentUser?.uid;
    if (currentUid == null) {
      isLoading.value = false;
      return;
    }

    isLoading.value = true;

    // Lắng nghe dữ liệu Realtime từ Firestore
    _ordersSubscription = _firestore
        .collection('orders')
        .where('sellerId', isEqualTo: currentUid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snapshot) {
      
      // 1. Cập nhật danh sách đơn hàng cho UI
      orders.value = snapshot.docs.map((doc) {
        return OrderModel.fromJson(
          doc.data(),
          docId: doc.id,
        );
      }).toList();

      // 2. Tự động lưu "Kết quả phân tích"
      _autoSaveAnalysis(currentUid);
      
      isLoading.value = false;
    }, onError: (error) {
      isLoading.value = false;
    });
  }

  /// Tích hợp lưu trữ kết quả phân tích: CHỈ TÍNH ĐƠN 'completed'
  Future<void> _autoSaveAnalysis(String uid) async {
    if (orders.isEmpty) return;

    try {
      double totalRevenue = 0;
      Map<String, double> monthlyRevenue = {};
      Map<String, int> productRanking = {}; 
      int completedOrdersCount = 0; // Biến đếm đơn thành công

      for (var order in orders) {
        // RÀNG BUỘC: Chỉ tính các đơn hàng đã hoàn thành
        if (order.status == 'completed') {
          completedOrdersCount++;
          totalRevenue += order.totalAmount;
          
          // Doanh thu tháng
          String monthKey = "${order.createdAt.year}_${order.createdAt.month.toString().padLeft(2, '0')}";
          monthlyRevenue[monthKey] = (monthlyRevenue[monthKey] ?? 0) + order.totalAmount;

          // Sản phẩm bán chạy
          for (var item in order.items) {
            String pid = item.productId;
            productRanking[pid] = (productRanking[pid] ?? 0) + item.quantity;
          }
        }
      }

      // Sắp xếp Top 10
      var sortedProducts = productRanking.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      var topProducts = Map.fromEntries(sortedProducts.take(10));

      // LƯU VÀO FIRESTORE
      await _firestore.collection('analysis_summaries').doc(uid).set({
        'totalRevenue': totalRevenue,
        'totalOrders': completedOrdersCount, // Đã sửa: Chỉ tính đơn thành công
        'monthlyRevenue': monthlyRevenue,
        'topProducts': topProducts,
        'lastUpdate': FieldValue.serverTimestamp(),
        'lastOrderTime': orders.first.createdAt, 
      }, SetOptions(merge: true));
      
    } catch (e) {
      print("Lỗi lưu kết quả phân tích: $e");
    }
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
      await _firestore.collection('orders').doc(docId).update({
        'status': 'completed',
      });
      Get.snackbar(
        "Thành công",
        "Đã cập nhật trạng thái đơn hàng thành Đã thanh toán.",
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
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
      await _firestore.collection('orders').doc(docId).update({
        'status': 'cancelled',
      });
      Get.snackbar(
        "Thành công",
        "Đã cập nhật trạng thái đơn hàng thành Đã hủy.",
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } catch (e) {
      Get.snackbar(
        "Lỗi",
        "Không thể cập nhật trạng thái: $e",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  // Xóa đơn hàng vĩnh viễn khỏi Firestore
  Future<void> deleteOrder(String docId) async {
    try {
      await _firestore.collection('orders').doc(docId).delete();
      Get.snackbar(
        "Thành công",
        "Đã xóa đơn hàng vĩnh viễn khỏi hệ thống.",
        backgroundColor: Colors.blue,
        colorText: Colors.white,
      );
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
