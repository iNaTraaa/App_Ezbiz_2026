import 'dart:math'; // Thêm để tạo mã ngẫu nhiên
import 'package:ezbiz/models/cart_models.dart';
import 'package:ezbiz/models/order_model.dart'; // Đảm bảo bạn đã tạo file này
import 'package:ezbiz/modules/profile/views/payment_settings_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/models/user_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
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
  UserModel? user;
  String? _currentOrderCode; // Lưu mã EZxxxx hiện tại
  bool _isLoading = true;
  bool _isCreatingOrder = true;

  @override
  void initState() {
    super.initState();
    _preparePayment();
  }

  // Bước 1: Vừa lấy thông tin User, vừa tạo Đơn hàng trên Firebase
  Future<void> _preparePayment() async {
    String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      // 1. Lấy thông tin thanh toán của Na Tra
      UserModel? fetchedUser = await DatabaseService().getUserInfo(uid);

      // 2. Tạo mã đơn hàng duy nhất
      String code = "EZ${Random().nextInt(9000) + 1000}";

      // 3. Khởi tạo đơn hàng trên Firestore với trạng thái CHỜ XÁC NHẬN
      OrderModel newOrder = OrderModel(
        orderCode: code,
        customerId: uid,
        totalAmount: totalAmount,
        status: 'pending_confirmation',
      );

      await DatabaseService().createOrder(newOrder);

      setState(() {
        user = fetchedUser;
        _currentOrderCode = code;
        _isLoading = false;
        _isCreatingOrder = false;
      });
    }
  }

  double get totalAmount =>
      widget.cartItems.fold(0, (sum, item) => sum + item.total);

  Widget _buildEmptyState() {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(40.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icon cảnh báo thân thiện
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.account_balance_wallet_outlined,
                    size: 80, color: Colors.orange),
              ),
              const SizedBox(height: 30),

              const Text(
                "Thông tin thanh toán bị trống!",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 15),

              const Text(
                "Na Tra vui lòng cập nhật số MoMo hoặc tài khoản ngân hàng để khách có thể quét mã nhé.",
                style: TextStyle(color: Colors.grey, fontSize: 14, height: 1.5),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 40),

              // Nút dẫn đến trang cài đặt
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  onPressed: () {
                    // Chuyển sang trang Settings và đợi tín hiệu quay về để làm mới dữ liệu
                    Get.to(() => const PaymentSettingsPage())?.then((value) {
                      if (value == true) {
                        setState(() => _isLoading = true);
                        _preparePayment(); // Gọi lại hàm khởi tạo đơn hàng
                      }
                    });
                  },
                  icon: const Icon(Icons.settings_suggest_outlined,
                      color: Colors.white),
                  label: const Text("CẬP NHẬT NGAY",
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2211C2),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                ),
              ),

              TextButton(
                onPressed: () => Get.back(),
                child: const Text("Quay lại sau",
                    style: TextStyle(color: Colors.grey)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _isCreatingOrder) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 10),
              Text("Đang khởi tạo đơn hàng cho Na Tra..."), //
            ],
          ),
        ),
      );
    }

    bool hasMoMo = user?.momoNo != null && user!.momoNo!.isNotEmpty;
    bool hasBank = user?.bankNo != null && user!.bankNo!.isNotEmpty;

    if (!hasMoMo && !hasBank) return _buildEmptyState();

    return DefaultTabController(
      length: (hasMoMo && hasBank) ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text("Thanh toán: $_currentOrderCode",
              style: const TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          bottom: TabBar(
            indicatorColor: momoColor,
            labelColor: momoColor,
            tabs: [
              if (hasMoMo) const Tab(text: "Ví MoMo", icon: Icon(Icons.wallet)),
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
                  if (hasMoMo) _buildMoMoTab(),
                  if (hasBank) _buildVietQRTab(),
                ],
              ),
            ),
            _buildBottomAction(),
          ],
        ),
      ),
    );
  }

  // Tự động gắn orderCode vào nội dung chuyển khoản MoMo
  Widget _buildMoMoTab() {
    String qrData =
        "2|99|${user!.momoNo}|${user!.bankOwner ?? user!.fullName}||0|0|${totalAmount.toInt()}|Thanh toan $_currentOrderCode|compact";
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 30),
          const Text("Vui lòng giữ nguyên nội dung chuyển khoản",
              style: TextStyle(color: Colors.red, fontSize: 12)),
          const SizedBox(height: 10),
          QrImageView(
            data: qrData,
            size: 250,
            embeddedImage: const AssetImage('lib/assets/images/momo_logo.png'),
            embeddedImageStyle: const QrEmbeddedImageStyle(size: Size(50, 50)),
          ),
          const SizedBox(height: 20),
          Text("Nội dung: $_currentOrderCode",
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.blue)),
        ],
      ),
    );
  }

  // Tự động gắn orderCode vào nội dung chuyển khoản VietQR
  Widget _buildVietQRTab() {
    String url =
        "https://img.vietqr.io/image/970436-${user!.bankNo}-v1oljVK.jpg?amount=${totalAmount.toInt()}&addInfo=${_currentOrderCode}&accountName=${Uri.encodeComponent(user!.bankOwner ?? "")}";
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 30),
          const Text("Quét mã để hệ thống EzBiz tự động nhận diện đơn hàng",
              style: TextStyle(fontSize: 12)), //
          const SizedBox(height: 10),
          Image.network(url, height: 350, fit: BoxFit.contain),
          const SizedBox(height: 15),
          Text("Nội dung: $_currentOrderCode",
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.blue)),
        ],
      ),
    );
  }

  Widget _buildBottomAction() {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: const BoxDecoration(color: Colors.white, boxShadow: [
        BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -5))
      ]),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Tổng tiền:"),
              Text(
                  NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                      .format(totalAmount),
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: momoColor)),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: () {
                // Thông báo chờ xác nhận tự động
                Get.defaultDialog(
                  title: "Đang chờ thanh toán",
                  middleText:
                      "Hệ thống EzBiz sẽ tự động duyệt đơn ngay khi nhận được tiền từ Na Tra.", //
                  textConfirm: "Đã hiểu",
                  confirmTextColor: Colors.white,
                  onConfirm: () => Get.until((route) => route.isFirst),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text("TÔI ĐÃ CHUYỂN KHOẢN",
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  // (Giữ nguyên hàm _buildEmptyState cũ của bạn ở đây...)
}
