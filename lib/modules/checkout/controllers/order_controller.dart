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
  static bool _isReconnecting = false;
  static final List<Function(Map<String, dynamic>)> wsListeners = [];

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
      
      // Tránh race condition: nếu local đã completed/cancelled mà server trả về pending_confirmation (do trễ DB), giữ lại trạng thái local.
      for (var i = 0; i < data.length; i++) {
        final newOrder = data[i];
        final localOrder = _orderList.firstWhereOrNull((o) => o.id == newOrder.id);
        if (localOrder != null) {
          if ((localOrder.status == 'completed' || localOrder.status == 'cancelled') &&
              newOrder.status == 'pending_confirmation') {
            newOrder.status = localOrder.status;
          }
        }
      }
      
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
    
    _webSocket = await OrderService.connectWebSocket(
      sellerId,
      (message) {
        print(">>> [OrderController] WebSocket nhận tin nhắn: $message");
        _handleIncomingWSMessage(message);
      },
      onDone: () {
        print(">>> [OrderController] WebSocket đã ngắt kết nối. Tiến hành kết nối lại...");
        _reconnectWS(sellerId);
      },
    );
  }

  // Tự động kết nối lại định kỳ mỗi 5 giây cho đến khi thành công
  void _reconnectWS(String sellerId) async {
    if (sellerId.isEmpty || _isReconnecting) return;
    _isReconnecting = true;
    _webSocket = null;

    while (_webSocket == null && _isReconnecting) {
      print(">>> [OrderController] Đang thử kết nối lại WebSocket sau 5 giây...");
      await Future.delayed(const Duration(seconds: 5));
      
      // Nếu user đã đăng xuất hoặc logout trong quá trình reconnect thì dừng
      if (_authController.currentUser.value == null) {
        _isReconnecting = false;
        break;
      }

      _webSocket = await OrderService.connectWebSocket(
        sellerId,
        (message) {
          print(">>> [OrderController] WebSocket nhận tin nhắn: $message");
          _handleIncomingWSMessage(message);
        },
        onDone: () {
          print(">>> [OrderController] WebSocket bị ngắt khi đang thử kết nối lại. Tiếp tục reconnect...");
          _reconnectWS(sellerId);
        },
      );
    }
    _isReconnecting = false;
  }

  // Xử lý tin nhắn WebSocket nhận được
  void _handleIncomingWSMessage(Map<String, dynamic> message) {
    // Kích hoạt tất cả listeners đã đăng ký
    for (var listener in wsListeners) {
      try {
        listener(message);
      } catch (e) {
        print("Lỗi truyền WS message cho listener: $e");
      }
    }

    try {
      final orderId = message['orderId'] ?? message['order_id'];
      final status = message['status'];
      if (orderId != null && status != null) {
        final index = _orderList.indexWhere((o) => o.id == orderId);
        if (index != -1) {
          final oldOrder = _orderList[index];
          _orderList[index] = OrderModel(
            id: oldOrder.id,
            orderCode: oldOrder.orderCode,
            customerId: oldOrder.customerId,
            sellerId: oldOrder.sellerId,
            items: oldOrder.items,
            totalAmount: oldOrder.totalAmount,
            status: status,
            isPrinted: oldOrder.isPrinted,
            createdAt: oldOrder.createdAt,
          );
          _orderList.refresh();
          print(">>> [OrderController] Cập nhật nhanh trạng thái đơn $orderId thành $status");
        }
      }
    } catch (e) {
      print(">>> [OrderController] Lỗi cập nhật nhanh từ WS: $e");
    }
    fetchOrders();
  }

  void _disconnectWS() {
    _isReconnecting = false;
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

  // Cập nhật trạng thái đơn hàng trên cả server và local
  Future<bool> updateOrderStatus(String orderId, String status) async {
    try {
      final success = await OrderService.updateOrderStatus(orderId, status);
      if (success) {
        final index = _orderList.indexWhere((o) => o.id == orderId);
        if (index != -1) {
          final oldOrder = _orderList[index];
          _orderList[index] = OrderModel(
            id: oldOrder.id,
            orderCode: oldOrder.orderCode,
            customerId: oldOrder.customerId,
            sellerId: oldOrder.sellerId,
            items: oldOrder.items,
            totalAmount: oldOrder.totalAmount,
            status: status,
            isPrinted: oldOrder.isPrinted,
            createdAt: oldOrder.createdAt,
          );
          _orderList.refresh();
          print(">>> [OrderController] Cập nhật nhanh trạng thái đơn $orderId thành $status qua updateOrderStatus");
        }
        await fetchOrders();
      }
      return success;
    } catch (e) {
      print("Lỗi cập nhật trạng thái đơn hàng trong controller: $e");
      return false;
    }
  }
}
