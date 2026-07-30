import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';

// Lớp điều khiển hàng đợi thanh toán 
// Lắng nghe trạng thái đơn hàng trên Firestore và xử lý nghiệp vụ khi thành công
class PaymentQueueController extends GetxController {
  // Hàm static để gọi controller nhanh từ bất kỳ đâu
  static PaymentQueueController get to => Get.find<PaymentQueueController>();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AudioPlayer _audioPlayer = AudioPlayer();

  // Danh sách Reactive lưu các đơn hàng đang chờ thanh toán hiển thị trên UI
  final RxList<OrderModel> pendingOrders = <OrderModel>[].obs;

  // Danh sách Reactive lưu lịch sử thông báo nhận tiền thành công của hàng đợi nền
  final RxList<OrderModel> completedNotifications = <OrderModel>[].obs;

  // Biến đếm số lượng thông báo nhận tiền chưa đọc để hiển thị Badge đỏ
  final RxInt unreadNotificationCount = 0.obs;

  // Bản đồ lưu trữ thông tin giỏ hàng của từng đơn hàng đang chờ
  // Key là document ID của đơn hàng trên Firestore
  final Map<String, List<CartItem>> _queueCartItems = {};

  // Bản đồ lưu các StreamSubscription để hủy lắng nghe khi đơn hàng kết thúc
  final Map<String, StreamSubscription<DocumentSnapshot>> _subscriptions = {};

  // Bộ định thời tự động quét và hủy các đơn hàng chờ quá hạn
  Timer? _autoCancelTimer;

  @override
  void onInit() {
    super.onInit();
    // Cấu hình tiền tố âm thanh cho AudioPlayer nếu cần
    AudioCache.instance.prefix = '';

    // Lắng nghe trạng thái đăng nhập để tự động khôi phục dữ liệu khi mở app
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user != null) {
        _restoreQueueAndNotifications(user.uid);
        _startAutoCancelTimer();
      } else {
        // Hủy toàn bộ lắng nghe và dọn dẹp bộ nhớ khi đăng xuất
        _autoCancelTimer?.cancel();
        _autoCancelTimer = null;
        for (var sub in _subscriptions.values) {
          sub.cancel();
        }
        _subscriptions.clear();
        _queueCartItems.clear();
        pendingOrders.clear();
        completedNotifications.clear();
        unreadNotificationCount.value = 0;
      }
    });
  }

  // Khôi phục hàng đợi thanh toán và lịch sử thông báo nhận tiền gần đây từ Firestore
  void _restoreQueueAndNotifications(String uid) async {
    try {
      //Khôi phục hàng đợi các đơn hàng đang chờ thanh toán
      final pendingSnapshot = await _firestore
          .collection('orders')
          .where('sellerId', isEqualTo: uid)
          .where('status', isEqualTo: 'pending_confirmation')
          .get();

      for (var doc in pendingSnapshot.docs) {
        final data = doc.data();
        OrderModel order = OrderModel.fromJson(data, docId: doc.id);
        
        // Tạo giỏ hàng CartItem giả lập từ OrderItem để phục vụ xử lý hoàn kho khi hủy
        List<CartItem> cartItems = order.items.map((item) {
          return CartItem(
            product: Product(
              id: item.productId,
              name: item.productName,
              price: item.price,
              stock: 0, // Số lượng tồn kho thật sẽ được đọc và cập nhật trong Transaction
              sku: '',
              category: '',
              provider: '',
              description: '',
            ),
            quantity: item.quantity,
          );
        }).toList();

        // Tự động hủy nếu đơn hàng chờ đã quá 30 phút
        final difference = DateTime.now().difference(order.createdAt);
        if (difference.inMinutes >= 30) {
          _queueCartItems[doc.id] = cartItems;
          cancelOrder(doc.id, isAuto: true, orderCode: order.orderCode);
          continue;
        }

        // Đăng ký lắng nghe ngầm cho đơn hàng
        addOrderToQueue(order, doc.id, cartItems);
      }
      debugPrint("[PaymentQueueController] Đã khôi phục thành công ${pendingSnapshot.docs.length} đơn hàng chờ.");

      // Khôi phục lịch sử 10 thông báo nhận tiền thành công gần nhất
      final completedSnapshot = await _firestore
          .collection('orders')
          .where('sellerId', isEqualTo: uid)
          .where('status', isEqualTo: 'completed')
          .limit(20) // Lấy nhiều hơn 10 đơn đề phòng độ trễ đồng bộ, sau đó sắp xếp cục bộ
          .get();

      List<OrderModel> tempCompleted = [];
      for (var doc in completedSnapshot.docs) {
        tempCompleted.add(OrderModel.fromJson(doc.data(), docId: doc.id));
      }

      // Sắp xếp cục bộ theo thời gian tạo giảm dần
      tempCompleted.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      // Lấy 10 đơn gần nhất đưa vào danh sách hiển thị
      completedNotifications.assignAll(tempCompleted.take(10));
    } catch (e) {
      debugPrint("[PaymentQueueController] Lỗi khi tự động khôi phục dữ liệu: $e");
    }
  }

  @override
  void onClose() {
    _autoCancelTimer?.cancel();
    // Hủy toàn bộ lắng nghe khi controller bị tiêu hủy tránh rò rỉ bộ nhớ
    for (var sub in _subscriptions.values) {
      sub.cancel();
    }
    _subscriptions.clear();
    _audioPlayer.dispose();
    super.onClose();
  }

  // Đưa đơn hàng vào hàng đợi chờ thanh toán dưới nền
  void addOrderToQueue(
      OrderModel order, String docId, List<CartItem> cartItems) {
    // Nếu đơn hàng này đã tồn tại trong hàng đợi lắng nghe thì bỏ qua
    if (_subscriptions.containsKey(docId)) return;

    // Gán document ID cho order model
    order.id = docId;

    // Thêm vào danh sách theo dõi
    pendingOrders.add(order);
    // Sắp xếp lại từ gần nhất đến xa nhất (mới nhất lên đầu)
    pendingOrders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _queueCartItems[docId] = cartItems;

    // Bắt đầu lắng nghe sự thay đổi của đơn hàng trên Firestore
    var sub = _firestore
        .collection('orders')
        .doc(docId)
        .snapshots()
        .listen((snapshot) async {
      if (snapshot.exists) {
        final data = snapshot.data() as Map<String, dynamic>;
        String status = data['status'] ?? '';

        // Nếu trạng thái đơn chuyển sang 'completed' (Đã thanh toán)
        if (status == 'completed') {
          // Lấy model đơn hàng hoàn chỉnh (chuyển đổi từ dữ liệu mới nhất)
          OrderModel completedOrder =
              OrderModel.fromJson(data, docId: snapshot.id);

          // Xử lý logic nghiệp vụ sau khi thanh toán thành công
          await _handlePaymentSuccess(
              docId, completedOrder, _queueCartItems[docId] ?? cartItems);
        } else if (status == 'cancelled') {
          // Nếu đơn hàng bị hủy từ nơi khác 
          final itemsToRefund = _queueCartItems[docId] ?? cartItems;
          _subscriptions[docId]?.cancel();
          _subscriptions.remove(docId);
          _queueCartItems.remove(docId);
          pendingOrders.removeWhere((o) => o.id == docId);

          if (itemsToRefund.isNotEmpty) {
            await ProductController().increaseStockAfterCancellation(itemsToRefund);
          }
        }
      }
    });

    // Lưu luồng lắng nghe
    _subscriptions[docId] = sub;
    debugPrint(
        "[PaymentQueueController] Bắt đầu lắng nghe đơn hàng ngầm: ${order.orderCode} (ID: $docId)");
  }

  /// Xử lý logic khi khách hàng thanh toán thành công
  Future<void> _handlePaymentSuccess(
      String docId, OrderModel order, List<CartItem> cartItems) async {
    try {
      // Hủy Stream lắng nghe và dọn dẹp hàng đợi
      _subscriptions[docId]?.cancel();
      _subscriptions.remove(docId);
      _queueCartItems.remove(docId);
      pendingOrders.removeWhere((o) => o.id == docId);

      // Thêm vào danh sách lịch sử thông báo nhận tiền thành công
      completedNotifications.insert(0, order);
      // Sắp xếp lại danh sách từ gần nhất đến xa nhất (mới nhất lên đầu)
      completedNotifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      // Tăng số lượng tin chưa đọc để hiển thị Badge đỏ ở chuông thông báo
      unreadNotificationCount.value++;

      // Bỏ dòng trừ kho tại đây vì đã trừ kho trước đó khi tạo đơn
      // await ProductController().decreaseStockAfterPayment(cartItems);

      // Chuẩn bị dữ liệu lịch sử giao dịch
      String combinedNames = cartItems.map((e) => e.product.name).join(", ");
      int totalQty = cartItems.fold(0, (sum, item) => sum + item.quantity);
      int currentStock =
          cartItems.isNotEmpty ? cartItems.first.product.stock : 0;
      int quantitySold = cartItems.isNotEmpty ? cartItems.first.quantity : 0;

      InventoryTransaction transactionData = InventoryTransaction(
        id: order.orderCode ?? "EZ",
        productId: cartItems.isNotEmpty ? cartItems.first.product.id : "MULTI",
        productName: combinedNames,
        type: "export",
        quantity: totalQty,
        priceAtTime: order.totalAmount / (totalQty > 0 ? totalQty : 1),
        totalValue: order.totalAmount,
        timestamp: DateTime.now(),
        note: "Bán hàng thành công (Nền) - Mã đơn: ${order.orderCode}",
        stockAfter: currentStock - quantitySold,
      );

      // Lưu lịch sử giao dịch vào Firebase của người dùng
      String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        await _firestore
            .collection('users')
            .doc(uid)
            .collection('transactions')
            .add(transactionData.toMap());
      }

      // Phát âm thanh báo thành công vui nhộn (sử dụng beep.mp3 sẵn có)
      try {
        await _audioPlayer.play(AssetSource('lib/assets/sounds/success.mp3'));
      } catch (audioError) {
        debugPrint("[PaymentQueueController] Lỗi phát âm thanh: $audioError");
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
    } catch (e) {
      debugPrint(
          "[PaymentQueueController] Lỗi khi xử lý sau thanh toán nền: $e");
    }
  }

  // Khởi chạy bộ định thời tự động hủy đơn hết hạn (30 phút)
  void _startAutoCancelTimer() {
    _autoCancelTimer?.cancel();
    _autoCancelTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _checkAndAutoCancelOrders();
    });
  }

  // Quét danh sách các đơn hàng chờ trong hàng đợi để tự động hủy nếu quá hạn
  void _checkAndAutoCancelOrders() {
    final now = DateTime.now();
    final expiredOrders = pendingOrders.where((order) {
      final difference = now.difference(order.createdAt);
      return difference.inMinutes >= 30;
    }).toList();

    for (var order in expiredOrders) {
      if (order.id != null) {
        debugPrint("[PaymentQueueController] Tự động hủy đơn hàng hết hạn: ${order.orderCode}");
        cancelOrder(order.id!, isAuto: true, orderCode: order.orderCode);
      }
    }
  }

  // Hủy đơn hàng và xóa khỏi hàng đợi
  Future<void> cancelOrder(String docId, {bool isAuto = false, String? orderCode}) async {
    try {
      // Lấy mã đơn hàng trước khi xóa khỏi bộ nhớ tạm
      String code = orderCode ?? "";
      if (code.isEmpty) {
        final orderInPending = pendingOrders.firstWhereOrNull((o) => o.id == docId);
        if (orderInPending != null) {
          code = orderInPending.orderCode ?? "";
        }
      }

      final itemsToRefund = _queueCartItems[docId];

      // Hủy kết nối lắng nghe
      _subscriptions[docId]?.cancel();
      _subscriptions.remove(docId);
      _queueCartItems.remove(docId);
      pendingOrders.removeWhere((o) => o.id == docId);

      // Cập nhật trạng thái đơn hàng trên Firestore thành 'cancelled'
      await _firestore
          .collection('orders')
          .doc(docId)
          .update({'status': 'cancelled'});

      // Thực hiện hoàn kho nếu có sản phẩm
      if (itemsToRefund != null && itemsToRefund.isNotEmpty) {
        await ProductController().increaseStockAfterCancellation(itemsToRefund);
      }

      Get.snackbar(
        isAuto ? "Đơn hàng tự động hủy" : "Đã hủy đơn hàng",
        isAuto
            ? "Đơn hàng $code đã tự động hủy do hết hạn thanh toán (30 phút) và đã được hoàn kho."
            : "Đơn hàng $code đã được xóa khỏi hàng đợi thanh toán và đã hoàn kho.",
        backgroundColor: isAuto ? Colors.grey.shade700 : Colors.orange,
        colorText: Colors.white,
      );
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
