import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/views/success_page.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/profile/views/payment_settings_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/profile/controllers/user_controller.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:ezbiz/modules/checkout/controllers/payment_queue_controller.dart';

class PaymentPage extends StatefulWidget {
  final List<CartItem> cartItems;
  // Callback dùng để xóa giỏ hàng ở CheckoutPage khi nhấn "Tạo đơn mới"
  final VoidCallback? onNewOrder;

  const PaymentPage({super.key, required this.cartItems, this.onNewOrder});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  final Color momoColor = const Color(0xFFA50064);
  final Color ezBizColor = const Color(0xFF2211C2);

  UserModel? user;
  String? _currentOrderCode;
  String? _currentOrderId;
  bool _isLoading = true;
  bool _canPop = false; // Chặn quay lại
  StreamSubscription<DocumentSnapshot>? _orderSubscription;

  @override
  void initState() {
    super.initState();
    _preparePayment();
  }

  @override
  void dispose() {
    _orderSubscription?.cancel();
    super.dispose();
  }

  // Tạo đơn hàng và bắt đầu lắng nghe trạng thái
  Future<void> _preparePayment() async {
    try {
      String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      UserModel? fetchedUser = await UserController().getUserInfo(uid);

      bool hasMoMo =
          fetchedUser?.momoNo != null && fetchedUser!.momoNo!.isNotEmpty;
      bool hasBank =
          fetchedUser?.bankNo != null && fetchedUser!.bankNo!.isNotEmpty;

      if (!hasMoMo && !hasBank) {
        setState(() => _isLoading = false);
        _showMissingPaymentInfoDialog();
        return;
      }

      String formattedDate = DateFormat('yyMMddHHmmss').format(DateTime.now());
      int randomSuffix = Random().nextInt(100);
      String code =
          "EZ$formattedDate${randomSuffix.toString().padLeft(2, '0')}";

      //  Map danh sách sản phẩm sang OrderItem
      List<OrderItem> orderItems = widget.cartItems
          .map((item) => OrderItem(
                productId: item.product.id,
                productName: item.product.name,
                quantity: item.quantity,
                price: item.product.price,
              ))
          .toList();

      // Truyền tham số items vào OrderModel
      OrderModel newOrder = OrderModel(
        orderCode: code,
        customerId: "Khách Hàng: ${Random().nextInt(9999)}",
        sellerId: uid,
        items: orderItems,
        totalAmount: totalAmount,
        status: 'pending_confirmation',
        createdAt: DateTime.now(),
      );

      String? orderId = await OrderController().createOrder(newOrder);

      if (orderId != null) {
        // Trừ kho ngay khi bắt đầu vào trang thanh toán để giữ chỗ hàng
        await ProductController().decreaseStockAfterPayment(widget.cartItems);

        setState(() {
          user = fetchedUser;
          _currentOrderCode = code;
          _currentOrderId = orderId;
          _isLoading = false;
        });
        _listenToOrder(orderId);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      Get.snackbar("Lỗi hệ thống", "Khởi tạo thất bại: $e",
          backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

  // Tự động chuyển trang khi thấy status là 'completed'
  void _listenToOrder(String orderId) {
    _orderSubscription = FirebaseFirestore.instance
        .collection('orders')
        .doc(orderId)
        .snapshots()
        .listen((snapshot) async {
      if (snapshot.exists) {
        final data = snapshot.data() as Map<String, dynamic>;
        String status = data['status'] ?? '';

        if (status == 'completed') {
          OrderModel completedOrder =
              OrderModel.fromJson(data, docId: snapshot.id);

          try {
            // Bỏ trừ kho vì đã trừ kho lúc tạo đơn
            // await ProductController().decreaseStockAfterPayment(widget.cartItems);

            // Chuẩn bị dữ liệu lịch sử giao dịch
            String combinedNames =
                widget.cartItems.map((e) => e.product.name).join(", ");
            int totalQty =
                widget.cartItems.fold(0, (sum, item) => sum + item.quantity);
            int currentStock = widget.cartItems.first.product.stock;
            int quantitySold = widget.cartItems.first.quantity;
            InventoryTransaction transactionData = InventoryTransaction(
              id: completedOrder.orderCode ?? "EZ",
              productId: widget.cartItems.isNotEmpty
                  ? widget.cartItems.first.product.id
                  : "MULTI",
              productName: combinedNames,
              type: "export",
              quantity: totalQty,
              priceAtTime:
                  completedOrder.totalAmount / (totalQty > 0 ? totalQty : 1),
              totalValue: completedOrder.totalAmount,
              timestamp: DateTime.now(),
              note: "Bán hàng thành công - Mã đơn: ${completedOrder.orderCode}",
              stockAfter: currentStock - quantitySold,
            );

            // Lưu lịch sử giao dịch
            String? uid = FirebaseAuth.instance.currentUser?.uid;
            if (uid != null) {
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('transactions')
                  .add(transactionData.toMap());
            }

            // Chuyển sang trang Success
            setState(() {
              _canPop = true;
            });
            Get.off(
              () => SuccessPage(order: completedOrder),
              transition: Transition.fade,
              duration: const Duration(milliseconds: 800),
            );
          } catch (e) {
            debugPrint("Lỗi khi xử lý sau thanh toán: $e");
            Get.snackbar("Cảnh báo",
                "Thanh toán thành công nhưng cập nhật dữ liệu gặp lỗi.",
                backgroundColor: Colors.redAccent);
          }
        }
      }
    });
  }

  Future<bool> _showCancelConfirmationDialog() async {
    bool confirm = await Get.dialog<bool>(
          Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Colors.orange, size: 50),
                  const SizedBox(height: 16),
                  const Text(
                    "Hủy thanh toán?",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "Bạn có chắc muốn quay lại không? Đơn hàng hiện tại trên hệ thống sẽ bị xóa (Giỏ hàng của bạn vẫn được giữ nguyên).",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.black54),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Get.back(result: false),
                          child: const Text("Không"),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red),
                          onPressed: () => Get.back(result: true),
                          child: const Text(
                            "Đồng ý",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ) ??
        false;

    return confirm;
  }

  // Các hàm Dialog và Build Widget giữ nguyên bên dưới
  void _showMissingPaymentInfoDialog() {
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                    color: Colors.orange.shade50, shape: BoxShape.circle),
                child: const Icon(Icons.account_balance_wallet_outlined,
                    size: 50, color: Colors.orange),
              ),
              const SizedBox(height: 20),
              const Text("Chưa có thông tin nhận tiền",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Get.back();
                    Get.to(() => const PaymentSettingsPage())?.then((_) {
                      setState(() => _isLoading = true);
                      _preparePayment();
                    });
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: ezBizColor),
                  child: const Text("Thiết lập ngay",
                      style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: false,
    );
  }

  void _showConfirmPaymentDialog() {
    Get.dialog(
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          shape: BoxShape.circle)),
                  const Icon(Icons.check_circle_rounded,
                      size: 60, color: Colors.green),
                ],
              ),
              const SizedBox(height: 24),
              const Text("Xác nhận thanh toán",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              const Text("Bạn chỉ nhấn xác nhận khi đã nhận đủ số tiền nhé.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: Colors.black54)),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                      child: TextButton(
                          onPressed: () => Get.back(),
                          child: const Text("Quay lại"))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Get.back();
                        _processPaymentCompletion();
                      },
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green),
                      child: const Text("Xác nhận",
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _processPaymentCompletion() async {
    if (_currentOrderId == null) return;
    Get.dialog(
        const Center(child: CircularProgressIndicator(color: Colors.white)),
        barrierDismissible: false);
    try {
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(_currentOrderId)
          .update({'status': 'completed'});
      if (Get.isDialogOpen!) Get.back();
    } catch (e) {
      if (Get.isDialogOpen!) Get.back();
      Get.snackbar("Lỗi", "Không thể cập nhật: $e",
          backgroundColor: Colors.red);
    }
  }

  double get totalAmount =>
      widget.cartItems.fold(0, (sum, item) => sum + item.total);

  @override
  Widget build(BuildContext context) {
    if (_isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (user == null) return const SizedBox();

    bool hasMoMo = user?.momoNo != null && user!.momoNo!.isNotEmpty;
    bool hasBank = user?.bankNo != null && user!.bankNo!.isNotEmpty;

    return DefaultTabController(
      length: (hasMoMo && hasBank) ? 2 : 1,
      child: PopScope(
        canPop: _canPop,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;

          bool shouldPop = await _showCancelConfirmationDialog();
          if (shouldPop) {
            if (_currentOrderId != null) {
              try {
                // Hoàn trả lại kho do người dùng hủy đơn hàng thanh toán
                await ProductController().increaseStockAfterCancellation(widget.cartItems);

                await FirebaseFirestore.instance
                    .collection('orders')
                    .doc(_currentOrderId)
                    .delete();
              } catch (e) {
                print("Lỗi khi xóa đơn hàng nháp: $e");
              }
            }
            setState(() {
              _canPop = true;
            });
            Get.back();
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text("Thanh toán: $_currentOrderCode"),
            bottom: TabBar(
              indicatorColor: ezBizColor,
              tabs: [
                if (hasMoMo) const Tab(text: "Ví MoMo", icon: Icon(Icons.wallet)),
                if (hasBank)
                  const Tab(text: "Ngân hàng", icon: Icon(Icons.account_balance)),
              ],
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: TabBarView(
                  children: [
                    if (hasMoMo) _buildPaymentTab("MoMo", _buildMoMoQR()),
                    if (hasBank) _buildPaymentTab("VietQR", _buildVietQR()),
                  ],
                ),
              ),
              _buildAutoStatus(),
              _buildBottomAction(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentTab(String title, Widget qrWidget) {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 20),
          qrWidget,
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Text("Nội dung: $_currentOrderCode",
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                    fontSize: 16)),
          ),
          const Padding(
              padding: EdgeInsets.all(25.0),
              child: Text("Hệ thống tự động xác nhận khi đúng nội dung.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey))),
        ],
      ),
    );
  }

  Widget _buildMoMoQR() {
    String qrData =
        "2|99|${user!.momoNo}|${user!.fullName}||0|0|${totalAmount.toInt()}|$_currentOrderCode|compact";
    return QrImageView(data: qrData, size: 220, foregroundColor: momoColor);
  }

  Widget _buildVietQR() {
    String bankId = user?.bankName ?? "MB";
    String url =
        "https://img.vietqr.io/image/$bankId-${user!.bankNo}-compact.png?amount=${totalAmount.toInt()}&addInfo=$_currentOrderCode&accountName=${Uri.encodeComponent(user!.bankOwner ?? "")}";
    return Image.network(url, height: 320, fit: BoxFit.contain);
  }

  Widget _buildAutoStatus() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      color: Colors.green.withOpacity(0.05),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.green)),
          SizedBox(width: 12),
          Text("Đang chờ xác nhận từ ngân hàng...",
              style: TextStyle(
                  fontSize: 12,
                  color: Colors.green,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  // Hàm xử lý khi người bán nhấn Tạo đơn mới
  // Đơn hàng hiện tại sẽ được chuyển vào hàng đợi và giỏ hàng cũ được xóa
  void _handleCreateNewOrder() {
    if (_currentOrderId == null || user == null || _currentOrderCode == null) {
      Get.snackbar("Lỗi", "Đơn hàng chưa được tạo thành công",
          backgroundColor: Colors.redAccent, colorText: Colors.white);
      return;
    }

    // Ánh xạ giỏ hàng hiện tại sang danh sách OrderItem để truyền cho Controller hàng đợi
    List<OrderItem> orderItems = widget.cartItems
        .map((item) => OrderItem(
              productId: item.product.id,
              productName: item.product.name,
              quantity: item.quantity,
              price: item.product.price,
            ))
        .toList();

    // Tạo đối tượng OrderModel lưu trữ đầy đủ thông tin để theo dõi dưới nền
    OrderModel currentOrder = OrderModel(
      id: _currentOrderId,
      orderCode: _currentOrderCode,
      customerId: "Khách Hàng: ${Random().nextInt(1000)}",
      sellerId: FirebaseAuth.instance.currentUser?.uid ?? user!.id,
      items: orderItems,
      totalAmount: totalAmount,
      status: 'pending_confirmation',
      createdAt: DateTime.now(),
    );

    // Đẩy đơn hàng hiện tại vào Controller hàng đợi thanh toán dưới nền
    PaymentQueueController.to.addOrderToQueue(
      currentOrder,
      _currentOrderId!,
      widget.cartItems,
    );

    // Kích hoạt callback để xóa sạch giỏ hàng ở màn hình quét CheckoutPage
    widget.onNewOrder?.call();

    // Quay lại màn hình CheckoutPage để quét đơn mới
    setState(() {
      _canPop = true;
    });
    Get.back();
    Get.snackbar(
      "Đã đưa vào hàng đợi",
      "Đơn hàng $_currentOrderCode đã được theo dõi thanh toán tự động dưới nền.",
      backgroundColor: Colors.blue,
      colorText: Colors.white,
      duration: const Duration(seconds: 4),
      icon: const Icon(Icons.queue, color: Colors.white),
    );
  }

  Widget _buildBottomAction() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 30),
      decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)]),
      child: Row(
        children: [
          // Hiển thị số tiền cần thanh toán
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Cần thanh toán",
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
              Text(
                  NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                      .format(totalAmount),
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: ezBizColor)),
            ],
          ),
          const SizedBox(width: 12),
          // Nhóm các nút bấm thao tác bên phải
          Expanded(
            child: Row(
              children: [
                // Nút tạo đơn hàng mới và quay lại bán tiếp
                Expanded(
                  child: OutlinedButton(
                    onPressed: _handleCreateNewOrder,
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.blue,
                        side: const BorderSide(color: Colors.blue, width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: const Text("TẠO ĐƠN KHÁC",
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
                // Nút xác nhận thanh toán thủ công
                Expanded(
                  child: ElevatedButton(
                    onPressed: _showConfirmPaymentDialog,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: const Text("XÁC NHẬN",
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
