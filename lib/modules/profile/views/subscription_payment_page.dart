import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:ezbiz/modules/profile/models/subscription_checkout_model.dart';

class SubscriptionPaymentPage extends StatefulWidget {
  final CheckoutResponseModel checkoutData;
  final String userId;

  const SubscriptionPaymentPage({
    super.key,
    required this.checkoutData,
    required this.userId,
  });

  @override
  State<SubscriptionPaymentPage> createState() =>
      _SubscriptionPaymentPageState();
}

class _SubscriptionPaymentPageState extends State<SubscriptionPaymentPage> {
  WebSocket? _directSocket;
  Function(Map<String, dynamic>)? _orderWsListener;
  Timer? _countdownTimer;
  int _remainingSeconds = 15 * 60; // 15 phút đếm ngược
  bool _isSuccess = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
    _setupWebSocketListeners();
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        if (mounted) {
          setState(() {
            _remainingSeconds--;
          });
        }
      } else {
        timer.cancel();
      }
    });
  }

  String _formatDuration(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatCurrency(double amount) {
    final formatter = NumberFormat("#,###", "vi_VN");
    return "${formatter.format(amount).replaceAll(",", ".")} đ";
  }

  // Thiết lập cơ chế lắng nghe WebSocket đa tầng (Cả qua OrderController toàn cục và kết nối Direct WSS)
  Future<void> _setupWebSocketListeners() async {
    // 1. Kênh 1: Lắng nghe qua OrderController.wsListeners (Kênh WebSocket bán hàng đang hoạt động rất ổn định)
    _orderWsListener = (Map<String, dynamic> message) {
      print(
          ">>> [SubscriptionPaymentPage] Nhận tin nhắn từ OrderController WS: $message");
      _checkAndHandleActivation(message);
    };
    OrderController.wsListeners.add(_orderWsListener!);

    // 2. Kênh 2: Mở kết nối trực tiếp WebSocket dùng dart:io (tương thích hoàn hảo với ngrok & wss)
    await _connectDirectWebSocket();
  }

  Future<void> _connectDirectWebSocket() async {
    try {
      String targetUserId = widget.userId;
      if (targetUserId.isEmpty) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        targetUserId =
            prefs.getString('user_id') ?? prefs.getString('userId') ?? '';
      }

      final wsBaseUrl = AppConfig.baseUrl
          .replaceAll("http://", "ws://")
          .replaceAll("https://", "wss://");

      // Thử kết nối theo URL chuẩn hướng dẫn
      final urls = [
        "$wsBaseUrl/ws/$targetUserId",
        "$wsBaseUrl/api/orders/ws/orders/$targetUserId",
      ];

      for (var url in urls) {
        if (targetUserId.isEmpty) break;
        try {
          print(
              ">>> [SubscriptionPaymentPage] Đang thử kết nối WebSocket tới: $url");
          final socket =
              await WebSocket.connect(url).timeout(const Duration(seconds: 5));
          _directSocket = socket;
          print(
              ">>> [SubscriptionPaymentPage] Kết nối WebSocket thành công tới: $url");

          _directSocket?.listen(
            (data) {
              try {
                print(
                    ">>> [SubscriptionPaymentPage] Direct WS nhận data: $data");
                final msg = jsonDecode(data);
                if (msg is Map<String, dynamic>) {
                  _checkAndHandleActivation(msg);
                }
              } catch (e) {
                print("Lỗi parse Direct WS data: $e");
              }
            },
            onError: (err) {
              print(">>> [SubscriptionPaymentPage] Direct WS lỗi: $err");
            },
            onDone: () {
              print(">>> [SubscriptionPaymentPage] Direct WS đã đóng.");
            },
          );
          break; // Đã kết nối được một đường dẫn thì không cần thử tiếp
        } catch (e) {
          print(
              ">>> [SubscriptionPaymentPage] Thử kết nối $url không thành công: $e");
        }
      }
    } catch (e) {
      print("Lỗi khởi tạo Direct WebSocket: $e");
    }
  }

  void _checkAndHandleActivation(Map<String, dynamic> msg) {
    final type = msg['type']?.toString();
    final orderCode =
        msg['orderCode']?.toString() ?? msg['order_code']?.toString();
    final planId = msg['planId']?.toString() ?? msg['plan_id']?.toString();

    // Kiểm tra đúng loại sự kiện kích hoạt gói SaaS
    if (type == 'SUBSCRIPTION_ACTIVATED' ||
        type == 'subscription_activated' ||
        (orderCode != null && orderCode == widget.checkoutData.orderCode)) {
      _onPaymentSuccess(msg);
    }
  }

  void _onPaymentSuccess(Map<String, dynamic> msg) {
    if (_isSuccess) return;
    setState(() {
      _isSuccess = true;
    });
    _countdownTimer?.cancel();
    if (Get.isRegistered<AuthController>()) {
      Get.find<AuthController>().checkLoginStatus();
    }

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded,
                    color: Colors.green, size: 48),
              ),
              const SizedBox(height: 20),
              const Text(
                "Thanh Toán Thành Công!",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                msg['message'] ??
                    "Gói dịch vụ ${widget.checkoutData.planName} đã được kích hoạt thành công.",
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14, color: Colors.grey.shade700, height: 1.4),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  onPressed: () {
                    Get.back(); // Đóng dialog
                    Get.back(result: true); // Thoát về màn hình trước
                  },
                  child: const Text(
                    "Bắt Đầu Sử Dụng",
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: false,
    );
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    Get.snackbar(
      "Đã sao chép",
      "$label đã được lưu vào bộ nhớ tạm",
      snackPosition: SnackPosition.TOP,
      backgroundColor: const Color(0xFF0284C7),
      colorText: Colors.white,
      duration: const Duration(seconds: 2),
      margin: const EdgeInsets.all(15),
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    if (_orderWsListener != null) {
      OrderController.wsListeners.remove(_orderWsListener);
    }
    _directSocket?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final checkout = widget.checkoutData;
    final bank = checkout.bankInfo;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF0F172A), size: 20),
          onPressed: () => Get.back(),
        ),
        title: const Text(
          "Thanh Toán Gói Dịch Vụ",
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
        child: Column(
          children: [
            // Thanh đếm ngược thời gian thanh toán
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.timer_outlined,
                      color: Color(0xFF0284C7), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    "Mã thanh toán hết hạn sau: ",
                    style: TextStyle(color: Colors.grey.shade800, fontSize: 13),
                  ),
                  Text(
                    _formatDuration(_remainingSeconds),
                    style: const TextStyle(
                      color: Color(0xFF0284C7),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Card mã QR thanh toán
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const Text(
                    "Quét mã VietQR để thanh toán",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Mở ứng dụng ngân hàng hoặc ví điện tử để quét mã",
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),

                  // Ảnh QR Code
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: Image.network(
                        checkout.qrUrl,
                        width: 260,
                        height: 230,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            width: 260,
                            height: 230,
                            color: Colors.grey.shade100,
                            child: const Center(
                              child: CircularProgressIndicator(
                                  color: Color(0xFF0284C7)),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 230,
                          height: 230,
                          color: Colors.grey.shade100,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.qr_code_2_rounded,
                                  size: 60, color: Colors.grey.shade400),
                              const SizedBox(height: 8),
                              Text("Không thể tải mã QR",
                                  style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "Đang chờ hệ thống ghi nhận chuyển khoản...",
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Card chi tiết thông tin chuyển khoản thủ công
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Hoặc chuyển khoản thủ công",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildInfoRow("Ngân hàng:", bank.bankName),
                  const Divider(height: 18),
                  _buildCopyableRow(
                    label: "Số tài khoản:",
                    value: bank.accountNumber,
                    copyLabel: "Số tài khoản",
                  ),
                  const Divider(height: 18),
                  _buildInfoRow("Chủ tài khoản:", bank.accountOwner),
                  const Divider(height: 18),
                  _buildInfoRow(
                    "Số tiền:",
                    _formatCurrency(checkout.amount),
                    valueColor: const Color(0xFF0284C7),
                    isBold: true,
                  ),
                  const Divider(height: 18),
                  _buildCopyableRow(
                    label: "Nội dung chuyển khoản:",
                    value: bank.transferContent,
                    copyLabel: "Nội dung chuyển khoản",
                    isHighlight: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Ghi chú quan trọng
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded,
                      color: Color(0xFFD97706), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "Vui lòng nhập đúng chính xác Nội dung chuyển khoản '${bank.transferContent}' để hệ thống tự động kích hoạt gói cước trong vòng 5-10 giây.",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.brown.shade800,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value,
      {Color? valueColor, bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? const Color(0xFF0F172A),
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCopyableRow({
    required String label,
    required String value,
    required String copyLabel,
    bool isHighlight = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        const SizedBox(width: 8),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _copyToClipboard(value, copyLabel),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isHighlight
                  ? const Color(0xFFFEF2F2)
                  : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isHighlight
                    ? const Color(0xFFFECACA)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isHighlight
                        ? Colors.red.shade700
                        : const Color(0xFF0F172A),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.copy_rounded,
                  size: 14,
                  color: isHighlight
                      ? Colors.red.shade700
                      : const Color(0xFF0284C7),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
