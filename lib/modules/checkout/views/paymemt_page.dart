import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/views/success_page.dart';
import 'package:ezbiz/modules/profile/views/payment_settings_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/profile/controllers/user_controller.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

class PaymentPage extends StatefulWidget {
  final List<CartItem> cartItems;
  const PaymentPage({super.key, required this.cartItems});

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
  StreamSubscription<DocumentSnapshot>? _orderSubscription;

  @override
  void initState() {
    super.initState();
    _preparePayment();
  }

  @override
  void dispose() {
    // Rất quan trọng: Hủy lắng nghe khi thoát trang để tránh tốn tài nguyên
    _orderSubscription?.cancel();
    super.dispose();
  }

  Future<void> _preparePayment() async {
    try {
      String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      UserModel? fetchedUser = await UserController().getUserInfo(uid);

      // Tạo mã đơn hàng chuẩn: viết hoa, không dấu cách
      String code = "EZ${Random().nextInt(9000) + 1000}";

      OrderModel newOrder = OrderModel(
        orderCode: code,
        customerId: "GUEST_${Random().nextInt(1000)}",
        sellerId: uid,
        totalAmount: totalAmount,
        status: 'pending_confirmation',
        createdAt: DateTime.now(),
      );

      // Lưu đơn hàng vào Firestore
      String? orderId = await OrderController().createOrder(newOrder);

      if (orderId != null) {
        setState(() {
          user = fetchedUser;
          _currentOrderCode = code;
          _currentOrderId = orderId;
          _isLoading = false;
        });

        // BẮT ĐẦU LẮNG NGHE: Ngay khi Backend đổi status -> UI sẽ tự nhảy
        _listenToOrder(orderId);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      Get.snackbar("Lỗi", "Khởi tạo thất bại: $e",
          backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

  void _listenToOrder(String orderId) {
    _orderSubscription = FirebaseFirestore.instance
        .collection('orders')
        .doc(orderId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        // Ép kiểu dữ liệu an toàn
        final data = snapshot.data() as Map<String, dynamic>;
        String status = data['status'] ?? '';

        // Nếu Backend đã chuyển trạng thái thành completed
        if (status == 'completed') {
          Get.to(const SuccessPage());
        }
      }
    });
  }

  // void _showPaymentSuccess() {
  //   // Ngắt lắng nghe để không hiện Dialog nhiều lần
  //   _orderSubscription?.cancel();
  // }

  double get totalAmount =>
      widget.cartItems.fold(0, (sum, item) => sum + item.total);

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    bool hasMoMo = user?.momoNo != null && user!.momoNo!.isNotEmpty;
    bool hasBank = user?.bankNo != null && user!.bankNo!.isNotEmpty;

    if (!hasMoMo && !hasBank) return _buildEmptyState();

    return DefaultTabController(
      length: (hasMoMo && hasBank) ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text("Đơn hàng: $_currentOrderCode"),
          centerTitle: true,
          bottom: TabBar(
            indicatorColor: ezBizColor,
            tabs: [
              if (hasMoMo) const Tab(text: "MoMo", icon: Icon(Icons.wallet)),
              if (hasBank)
                const Tab(text: "VietQR", icon: Icon(Icons.account_balance)),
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
            _buildAutoStatus(), // Dòng trạng thái chờ xác nhận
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
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Text("Nội dung chuyển khoản: $_currentOrderCode",
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.blue)),
          ),
          const Padding(
            padding: EdgeInsets.all(20.0),
            child: Text(
                "Lưu ý: Bạn phải ghi đúng nội dung để hệ thống tự động xác nhận đơn hàng.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ),
        ],
      ),
    );
  }

  Widget _buildMoMoQR() {
    String qrData =
        "2|99|${user!.momoNo}|${user!.fullName}||0|0|${totalAmount.toInt()}|$_currentOrderCode|compact";
    return QrImageView(data: qrData, size: 230, foregroundColor: momoColor);
  }

  Widget _buildVietQR() {
    String bankId = user?.bankName ?? "MB";
    String url =
        "https://img.vietqr.io/image/$bankId-${user!.bankNo}-compact.png?amount=${totalAmount.toInt()}&addInfo=$_currentOrderCode&accountName=${Uri.encodeComponent(user!.bankOwner ?? "")}";
    return Image.network(url, height: 320, fit: BoxFit.contain);
  }

  Widget _buildAutoStatus() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      color: Colors.green.withOpacity(0.05),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 12),
          Text("Đang chờ thanh toán...",
              style: TextStyle(fontSize: 12, color: Colors.green)),
        ],
      ),
    );
  }

  Widget _buildBottomAction() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)]),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Tổng thanh toán"),
              Text(
                  NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                      .format(totalAmount),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: ezBizColor)),
            ],
          ),
          ElevatedButton(
            onPressed: () =>
                Get.snackbar("Thông báo", "Yêu cầu đã gửi tới người bán."),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child:
                const Text("ĐÃ CHUYỂN", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Scaffold(
      appBar: AppBar(title: const Text("Thiếu thông tin")),
      body: Center(
        child: ElevatedButton(
          onPressed: () => Get.to(() => const PaymentSettingsPage()),
          child: const Text("Thiết lập tài khoản nhận tiền"),
        ),
      ),
    );
  }
}
