import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/profile/controllers/user_controller.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:ezbiz/modules/fnb/checkout/services/fnb_payment_service.dart';
import 'package:ezbiz/modules/profile/views/payment_settings_page.dart';
import 'package:ezbiz/modules/fnb/table/controllers/fnb_table_controller.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/views/success_page.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/history/controllers/fnb_order_history_controller.dart';

class FnbPaymentPage extends StatefulWidget {
  final String orderId;
  final String orderCode;
  final double totalAmount;
  final String tableName;
  final List<dynamic> items;

  const FnbPaymentPage({
    super.key,
    required this.orderId,
    required this.orderCode,
    required this.totalAmount,
    required this.tableName,
    required this.items,
  });

  @override
  State<FnbPaymentPage> createState() => _FnbPaymentPageState();
}

class _FnbPaymentPageState extends State<FnbPaymentPage> {
  final Color momoColor = const Color(0xFFA50064);
  final Color ezBizColor = const Color(0xFF2211C2);

  UserModel? user;
  String? _qrUrl;
  bool _isLoading = true;
  final FnbPaymentService _paymentService = FnbPaymentService();
  late final Function(Map<String, dynamic>) _wsListener;

  @override
  void initState() {
    super.initState();
    _preparePayment();
    _initWebSocketListener();
  }

  @override
  void dispose() {
    // Gỡ bỏ websocket listener
    OrderController.wsListeners.remove(_wsListener);
    super.dispose();
  }

  // Hàm xử lý khi thanh toán thành công (WebSockets / Xác nhận tiền mặt)
  void _onPaymentSuccess() {
    if (mounted) {
      // Map các items của F&B sang OrderItem của tạp hóa để tương thích với SuccessPage và PDF Invoice
      List<OrderItem> orderItems = widget.items.map((item) {
        return OrderItem(
          productId: item['foodItemId']?.toString() ?? '',
          productName: item['foodItemName']?.toString() ?? '',
          quantity: (item['quantity'] as num?)?.toInt() ?? 0,
          price: (item['price'] as num?)?.toDouble() ?? 0.0,
        );
      }).toList();

      OrderModel fnbOrder = OrderModel(
        id: widget.orderId,
        orderCode: widget.orderCode,
        customerId: "Bàn: ${widget.tableName}",
        sellerId: user?.id,
        items: orderItems,
        totalAmount: widget.totalAmount,
        status: 'completed',
        createdAt: DateTime.now(),
      );

      // Chuyển hướng sang SuccessPage giống hệt tạp hóa
      Get.off(
        () => SuccessPage(order: fnbOrder),
        transition: Transition.fade,
        duration: const Duration(milliseconds: 800),
      );

      // Tải lại lịch sử đơn hàng và doanh thu F&B ngày hôm nay trực tiếp để tránh độ trễ
      if (Get.isRegistered<FnbOrderHistoryController>()) {
        Get.find<FnbOrderHistoryController>().fetchOrders();
      } else {
        Get.put(FnbOrderHistoryController()).fetchOrders();
      }

      // Dọn dẹp giỏ hàng cục bộ của bàn này (nếu có)
      if (Get.isRegistered<FoodItemController>()) {
        Get.find<FoodItemController>().clearCartForTable(widget.tableName);
      }

      // Tải lại sơ đồ bàn ăn
      if (Get.isRegistered<FnbTableController>()) {
        Get.find<FnbTableController>().loadTables();
      }
    }
  }

  // Khởi tạo và đăng ký WebSocket listener
  void _initWebSocketListener() {
    _wsListener = (Map<String, dynamic> message) {
      final type = message['type'];
      final msgOrderId = message['orderId'] ?? message['order_id'];
      final status = message['status'];

      if ((type == 'fnb_order_completed' || type == 'order_completed' || status == 'completed') && 
          msgOrderId == widget.orderId) {
        _onPaymentSuccess();
      }
    };
    OrderController.wsListeners.add(_wsListener);
  }

  // Lấy thông tin tài khoản ngân hàng và QR link
  Future<void> _preparePayment() async {
    try {
      String? uid = Get.find<AuthController>().currentUser.value?.id;
      if (uid == null) return;

      UserModel? fetchedUser = await UserController().getUserInfo(uid);
      bool hasMoMo = fetchedUser?.momoNo != null && fetchedUser!.momoNo!.isNotEmpty;
      bool hasBank = fetchedUser?.bankNo != null && fetchedUser!.bankNo!.isNotEmpty;

      if (!hasMoMo && !hasBank) {
        setState(() => _isLoading = false);
        _showMissingPaymentInfoDialog();
        return;
      }

      // Lấy QR url động từ API backend
      final fetchedQrUrl = await _paymentService.generateQrLink(widget.orderId);

      setState(() {
        user = fetchedUser;
        _qrUrl = fetchedQrUrl;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      Get.snackbar("Lỗi hệ thống", "Không thể tải cấu hình thanh toán: $e",
          backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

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
              const Text("Chưa có cấu hình tài khoản",
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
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
                          color: Colors.green.withValues(alpha: 0.1),
                          shape: BoxShape.circle)),
                  const Icon(Icons.check_circle_rounded,
                      size: 60, color: Colors.green),
                ],
              ),
              const SizedBox(height: 24),
              const Text("Xác nhận tiền mặt",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              const Text("Bạn chỉ nhấn xác nhận khi đã thu đủ tiền mặt từ khách.",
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
                        _processManualPayment();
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

  // Gửi xác nhận thanh toán tiền mặt thủ công
  Future<void> _processManualPayment() async {
    Get.dialog(
        const Center(child: CircularProgressIndicator(color: Colors.white)),
        barrierDismissible: false);
    
    try {
      final String? uid = Get.find<AuthController>().currentUser.value?.id;
      if (uid == null) throw Exception("Chưa đăng nhập");

      final success = await _paymentService.confirmPaymentManual(widget.orderCode, uid);
      
      if (Get.isDialogOpen!) Get.back(); // Đóng loading dialog

      if (success) {
        _onPaymentSuccess();
      } else {
        throw Exception("API trả về lỗi hoặc timeout");
      }
    } catch (e) {
      if (Get.isDialogOpen!) Get.back(); // Đóng loading dialog
      Get.snackbar("Lỗi", "Không thể xác nhận thanh toán: $e",
          backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (user == null) return const SizedBox();

    bool hasMoMo = user?.momoNo != null && user!.momoNo!.isNotEmpty;
    bool hasBank = user?.bankNo != null && user!.bankNo!.isNotEmpty;

    return DefaultTabController(
      length: (hasMoMo && hasBank) ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text("Thanh Toán Bàn: ${widget.tableName}"),
          bottom: TabBar(
            indicatorColor: ezBizColor,
            tabs: [
              if (hasMoMo)
                const Tab(text: "Ví MoMo", icon: Icon(Icons.wallet)),
              if (hasBank)
                const Tab(
                    text: "Ngân hàng (VietQR)", icon: Icon(Icons.account_balance)),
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
                color: Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Text("Nội dung: ${widget.orderCode}",
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                    fontSize: 16)),
          ),
          const Padding(
              padding: EdgeInsets.all(25.0),
              child: Text("Hệ thống tự động giải phóng bàn khi phát hiện tiền vào đúng nội dung.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey))),
        ],
      ),
    );
  }

  Widget _buildMoMoQR() {
    String qrData =
        "2|99|${user!.momoNo}|${user!.fullName}||0|0|${widget.totalAmount.toInt()}|${widget.orderCode}|compact";
    return QrImageView(data: qrData, size: 220, foregroundColor: momoColor);
  }

  Widget _buildVietQR() {
    String bankId = user?.bankName ?? "MB";
    String url =
        "https://img.vietqr.io/image/$bankId-${user!.bankNo}-compact.png?amount=${widget.totalAmount.toInt()}&addInfo=${widget.orderCode}&accountName=${Uri.encodeComponent(user!.bankOwner ?? "")}";
    return Image.network(url, height: 320, fit: BoxFit.contain);
  }

  Widget _buildAutoStatus() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      color: Colors.green.withValues(alpha: 0.05),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.green)),
          SizedBox(width: 12),
          Text("Đang chờ thanh toán chuyển khoản...",
              style: TextStyle(
                  fontSize: 12,
                  color: Colors.green,
                  fontWeight: FontWeight.w500)),
        ],
      ),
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Tổng hóa đơn",
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
              Text(
                  NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                      .format(widget.totalAmount),
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: ezBizColor)),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Get.back(),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.grey.shade700,
                        side: BorderSide(color: Colors.grey.shade300, width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: const Text("ĐÓNG / BÁN TIẾP",
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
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
                            fontSize: 11,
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
