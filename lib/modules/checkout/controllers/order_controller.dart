import 'dart:async';
import 'dart:io';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/services/order_service.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:get/get.dart';

class OrderController extends GetxController {
  final AuthController _authController = Get.find<AuthController>();

  static final RxList<OrderModel> _orderList = <OrderModel>[].obs;
  static final RxBool _isLoading = true.obs;

  static bool _isCurrentlyFetching = false;
  static WebSocket? _webSocket;

  OrderController() {
    if (_orderList.isEmpty && !_isCurrentlyFetching) {
      fetchOrders();
    }
  }

  @override
  void onInit() {
    super.onInit();
    
    // Tự động load/clear và kết nối WebSocket khi đăng nhập/đăng xuất
    ever(_authController.currentUser, (user) {
      if (user != null) {
        fetchOrders();
        _connectWS(user.id ?? '');
      } else {
        _orderList.clear();
        _isLoading.value = true;
        _disconnectWS();
      }
    });

    if (_authController.currentUser.value != null) {
      fetchOrders();
      _connectWS(_authController.currentUser.value!.id ?? '');
    }
  }

  @override
  void onClose() {
    _disconnectWS();
    super.onClose();
  }

  // Tương thích ngược với các views truy vấn biến thường
  RxList<OrderModel> get orders => _orderList;
  RxBool get isLoading => _isLoading;

  // Tải danh sách đơn hàng từ server
  Future<void> fetchOrders() async {
    if (_isCurrentlyFetching) return;
    try {
      _isCurrentlyFetching = true;
      _isLoading.value = true;
      final data = await OrderService.getOrders();
      _orderList.assignAll(data);
    } catch (e) {
      print("Lỗi tải đơn hàng: $e");
    } finally {
      _isLoading.value = false;
      _isCurrentlyFetching = false;
    }
  }

  // Kết nối WebSocket để cập nhật danh sách đơn hàng realtime
  void _connectWS(String sellerId) async {
    if (sellerId.isEmpty) return;
    _disconnectWS();
    
    _webSocket = await OrderService.connectWebSocket(sellerId, (message) {
      print(">>> [OrderController] WebSocket nhận tin nhắn: $message");
      // Khi có sự thay đổi đơn hàng (ví dụ: new_order), tự động reload lại danh sách
      fetchOrders();
    });
  }

  void _disconnectWS() {
    _webSocket?.close();
    _webSocket = null;
  }

  // Tạo đơn hàng mới
  Future<String?> createOrder(OrderModel order) async {
    try {
      final currentUid = _authController.currentUser.value?.id;
      if (order.sellerId == null || order.sellerId!.isEmpty) {
        order.sellerId = currentUid;
      }
      
      final orderId = await OrderService.createOrder(order);
      if (orderId != null) {
        await fetchOrders(); // Reload lại danh sách sau khi tạo
      }
      return orderId;
    } catch (e) {
      print("Lỗi tạo đơn hàng: $e");
      return null;
    }
  }

  // Tải chi tiết một đơn hàng theo ID và cập nhật vào danh sách
  Future<OrderModel?> getOrderById(String orderId) async {
    try {
      final order = await OrderService.getOrderById(orderId);
      if (order != null) {
        final index = _orderList.indexWhere((o) => o.id == orderId);
        if (index != -1) {
          _orderList[index] = order;
        } else {
          _orderList.add(order);
        }
      }
      return order;
    } catch (e) {
      print("Lỗi tải chi tiết đơn hàng theo ID: $e");
      return null;
    }
  }
}
