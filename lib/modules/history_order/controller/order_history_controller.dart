import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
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

  // Lắng nghe dữ liệu Realtime từ Firestore
  void listenToOrders() {
    String? currentUid = _auth.currentUser?.uid;
    if (currentUid == null) {
      isLoading.value = false;
      return;
    }

    isLoading.value = true;

    // Lưu subscription để hủy sau
    _ordersSubscription = _firestore
        .collection('orders')
        .where('sellerId', isEqualTo: currentUid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snapshot) {
      orders.value = snapshot.docs.map((doc) {
        return OrderModel.fromJson(
          doc.data(),
          docId: doc.id,
        );
      }).toList();
      isLoading.value = false;
    }, onError: (error) {
      isLoading.value = false;
    });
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
      DateTime weekAgo = now.subtract(const Duration(days: 7));
      tempOrders = orders.where((o) => o.createdAt.isAfter(weekAgo));
    } else if (currentFilter.contains('30') ||
        currentFilter.contains('tháng')) {
      DateTime monthAgo = now.subtract(const Duration(days: 30));
      tempOrders = orders.where((o) => o.createdAt.isAfter(monthAgo));
    }
    else if (currentFilter.contains('năm')) {
      DateTime yearStart = DateTime(now.year, 1, 1); // Ngày 1/1 năm nay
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
}
