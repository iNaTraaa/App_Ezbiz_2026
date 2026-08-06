import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:ezbiz/modules/checkout/services/order_service.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';

class PaymentQueueController extends GetxController {
  static PaymentQueueController get to => Get.find<PaymentQueueController>();

  final AudioPlayer _audioPlayer = AudioPlayer();

  // Danh sách Reactive lưu các đơn hàng đang chờ thanh toán hiển thị trên UI
  final RxList<OrderModel> pendingOrders = <OrderModel>[].obs;

  // Danh sách Reactive lưu lịch sử thông báo nhận tiền thành công
  final RxList<OrderModel> completedNotifications = <OrderModel>[].obs;

  // Biến đếm số lượng thông báo nhận tiền chưa đọc để hiển thị Badge đỏ
  final RxInt unreadNotificationCount = 0.obs;

  // Bản đồ lưu trữ thông tin giỏ hàng của từng đơn hàng đang chờ (dùng để hoàn kho khi hủy)
  final Map<String, List<CartItem>> _queueCartItems = {};

  // Bộ định thời tự động quét và hủy các đơn hàng chờ quá hạn
  Timer? _autoCancelTimer;
  StreamSubscription? _ordersSubscription;
  String? activePayingOrderId;
  
  // Lưu trữ các ID đơn hàng đã bỏ qua thông báo (tránh lặp lại khi fetchOrders chạy lần 2)
  final Set<String> _skippedOrderIds = {};

  @override
  void onInit() {
    super.onInit();
    AudioCache.instance.prefix = '';

    // Đảm bảo OrderController được khởi tạo
    if (!Get.isRegistered<OrderController>()) {
      Get.put(OrderController(), permanent: true);
    }

    final orderController = Get.find<OrderController>();

    // Lắng nghe sự thay đổi danh sách đơn hàng từ OrderController
    _ordersSubscription = orderController.orders.listen((list) {
      _syncFromOrdersList(list);
    });

    // Khởi tạo đồng bộ ban đầu
    _syncFromOrdersList(orderController.orders);
    _startAutoCancelTimer();
  }

  void _syncFromOrdersList(List<OrderModel> list) {
    // Lưu lại danh sách ID đơn hàng chờ thanh toán trước khi cập nhật
    final oldPendingIds = pendingOrders.map((o) => o.id).toSet();

    // Cập nhật pendingOrders
    final pending =
        list.where((o) => o.status == 'pending_confirmation').toList();

    // Đối chiếu để rebuild map giỏ hàng _queueCartItems khi có đơn hàng mới xuất hiện
    for (var order in pending) {
      final docId = order.id;
      if (docId != null && !_queueCartItems.containsKey(docId)) {
        _queueCartItems[docId] = order.items.map((item) {
          return CartItem(
            product: Product(
              id: item.productId,
              name: item.productName,
              price: item.price,
              stock: 0,
              sku: '',
              category: '',
              provider: '',
              description: '',
            ),
            quantity: item.quantity,
          );
        }).toList();
      }
    }

    pendingOrders.assignAll(pending);
    pendingOrders.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Cập nhật completedNotifications (10 đơn hoàn thành gần nhất)
    final completed = list.where((o) => o.status == 'completed').toList();
    completed.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final oldCompletedCodes =
        completedNotifications.map((o) => o.orderCode).toSet();
    final newCompleted = completed.take(10).toList();

    completedNotifications.assignAll(newCompleted);

    print(
        ">>> [PaymentQueueController] --- CHI TIẾT TRẠNG THÁI CÁC TRƯỜNG ---");
    print(
        ">>> [PaymentQueueController] 1. unreadNotificationCount: ${unreadNotificationCount.value}");
    print(
        ">>> [PaymentQueueController] 2. pendingOrders (Chờ thanh toán: ${pendingOrders.length} đơn):");
    for (var o in pendingOrders) {
      print(
          ">>> [PaymentQueueController]    - Mã đơn: ${o.orderCode} | ID: ${o.id} | Trạng thái: ${o.status} | Tiền: ${o.totalAmount}đ");
    }
    print(
        ">>> [PaymentQueueController] 3. completedNotifications (Thông báo thành công: ${completedNotifications.length} đơn):");
    for (var o in completedNotifications) {
      print(
          ">>> [PaymentQueueController]    - Mã đơn: ${o.orderCode} | ID: ${o.id} | Trạng thái: ${o.status} | Tiền: ${o.totalAmount}đ");
    }
    print(
        ">>> [PaymentQueueController] 4. _queueCartItems (Giỏ hàng lưu tạm: ${_queueCartItems.keys.length} đơn):");
    _queueCartItems.forEach((key, val) {
      final itemsStr = val
          .map((item) => "${item.product.name} (SL:${item.quantity})")
          .join(", ");
      print(">>> [PaymentQueueController]    - Đơn ID $key: $itemsStr");
    });
    print(
        ">>> [PaymentQueueController] ---------------------------------------");

    // Phát hiện đơn hàng mới thanh toán thành công để đổ chuông báo
    for (var order in newCompleted) {
      if (order.orderCode != null &&
          !oldCompletedCodes.contains(order.orderCode)) {
        final docId = order.id;
        if (docId != null) {
          // Bỏ qua nếu đơn hàng không nằm trong hàng đợi chờ thanh toán trước đó
          if (!oldPendingIds.contains(docId)) {
            continue;
          }

          // Bỏ qua nếu nằm trong danh sách đã bỏ qua trước đó
          if (_skippedOrderIds.contains(docId)) {
            print(">>> [PaymentQueueController] Bỏ qua thông báo lặp lại cho đơn ${order.orderCode}");
            continue;
          }

          // Bỏ qua nếu đơn hàng đang được thanh toán trực tiếp trên màn hình
          if (docId == activePayingOrderId) {
            print(">>> [PaymentQueueController] Bỏ qua thông báo vì đơn ${order.orderCode} đang được thanh toán trực tiếp.");
            _skippedOrderIds.add(docId);
            
            // Tự động dọn dẹp sau 5 phút để tránh phình bộ nhớ
            Future.delayed(const Duration(minutes: 5), () {
              _skippedOrderIds.remove(docId);
            });
            continue;
          }
        }
        // Chỉ re-trigger nếu đơn hàng này từng nằm trong pendingOrders (nghĩa là vừa mới được thanh toán)
        // Hoặc thời gian tạo rất gần đây (trong vòng 1 phút)
        final isRecent =
            DateTime.now().difference(order.createdAt).inMinutes <= 1;
        if (isRecent) {
          _playSuccessAlert(order);
        }
      }
    }
  }

  void _playSuccessAlert(OrderModel order) async {
    unreadNotificationCount.value++;
    try {
      await _audioPlayer.play(AssetSource('lib/assets/sounds/success.mp3'));
    } catch (e) {
      print("Lỗi phát âm thanh: $e");
    }

    Get.snackbar(
      "Thanh toán thành công!",
      "Đơn hàng ${order.orderCode} đã nhận đủ tiền.",
      backgroundColor: Colors.green,
      colorText: Colors.white,
      duration: const Duration(seconds: 6),
      snackPosition: SnackPosition.TOP,
      margin: const EdgeInsets.all(12),
      icon: const Icon(Icons.check_circle, color: Colors.white),
    );
  }

  @override
  void onClose() {
    _autoCancelTimer?.cancel();
    _ordersSubscription?.cancel();
    _audioPlayer.dispose();
    super.onClose();
  }

  // Khởi chạy bộ định thời tự động hủy đơn hết hạn (30 phút)
  void _startAutoCancelTimer() {
    _autoCancelTimer?.cancel();
    _autoCancelTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _checkAndAutoCancelOrders();
    });
  }

  void _checkAndAutoCancelOrders() {
    final now = DateTime.now();
    final expiredOrders = pendingOrders.where((order) {
      final difference = now.difference(order.createdAt);
      return difference.inMinutes >= 30;
    }).toList();

    for (var order in expiredOrders) {
      if (order.id != null) {
        cancelOrder(order.id!, isAuto: true, orderCode: order.orderCode);
      }
    }
  }

  // Hủy đơn hàng và hoàn kho
  Future<void> cancelOrder(String docId,
      {bool isAuto = false, String? orderCode}) async {
    try {
      String code = orderCode ?? "";
      if (code.isEmpty) {
        final orderInPending =
            pendingOrders.firstWhereOrNull((o) => o.id == docId);
        if (orderInPending != null) {
          code = orderInPending.orderCode ?? "";
        }
      }

      final itemsToRefund = _queueCartItems[docId];

      // Gọi API cập nhật trạng thái đơn thành cancelled
      final success = await Get.find<OrderController>()
          .updateOrderStatus(docId, 'cancelled');
      if (success) {
        _queueCartItems.remove(docId);
        pendingOrders.removeWhere((o) => o.id == docId);

        // Thực hiện hoàn kho nếu có sản phẩm
        if (itemsToRefund != null && itemsToRefund.isNotEmpty) {
          await ProductController()
              .increaseStockAfterCancellation(itemsToRefund);
        }

        Get.snackbar(
          isAuto ? "Đơn hàng tự động hủy" : "Đã hủy đơn hàng",
          isAuto
              ? "Đơn hàng $code đã tự động hủy do hết hạn thanh toán (30 phút) và đã được hoàn kho."
              : "Đơn hàng $code đã được xóa khỏi hàng đợi thanh toán và đã hoàn kho.",
          backgroundColor: isAuto ? Colors.redAccent : Colors.orange,
          colorText: Colors.white,
        );
      } else {
        throw Exception("API không thực hiện được");
      }
    } catch (e) {
      Get.snackbar(
        "Lỗi khi hủy",
        "Không thể hủy đơn hàng: $e",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    }
  }
}
