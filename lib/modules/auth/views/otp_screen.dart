import 'dart:async'; // QUAN TRỌNG: Thư viện để quản lý Timer
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pinput/pinput.dart';
import '../services/otp_service.dart';
import '../services/forgot_password_service.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final bool isForgotPassword;
  const OtpScreen({
    super.key,
    required this.email,
    this.isForgotPassword = false,
  });

  @override
  State<OtpScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpScreen> {
  final pinController = TextEditingController();
  bool _isLoading = false;

  // Logic đếm ngược
  Timer? _timer;
  int _start = 60; // Bắt đầu từ 60 giây
  bool _canResend = false;

  @override
  void initState() {
    super.initState();
    _startTimer(); // Bắt đầu đếm ngược ngay khi màn hình hiện lên
  }

  @override
  void dispose() {
    _timer?.cancel(); // Hủy timer khi thoát màn hình để tránh rò rỉ bộ nhớ
    pinController.dispose();
    super.dispose();
  }

  // Hàm khởi chạy hoặc reset bộ đếm
  void _startTimer() {
    setState(() {
      _canResend = false;
      _start = 60;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_start == 0) {
        setState(() {
          _canResend = true;
          timer.cancel();
        });
      } else {
        setState(() {
          _start--;
        });
      }
    });
  }

  void _showGetXSnackbar({
    required String title,
    required String message,
    required Color color,
    required IconData icon,
  }) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: color.withOpacity(0.9),
      colorText: Colors.white,
      icon: Icon(icon, color: Colors.white, size: 30),
      margin: const EdgeInsets.all(15),
      borderRadius: 15,
      duration: const Duration(seconds: 2),
    );
  }

  final defaultPinTheme = PinTheme(
    width: 50,
    height: 60,
    textStyle: const TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.bold,
      color: Colors.black,
    ),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      boxShadow: [
        BoxShadow(
          color: Colors.black12,
          blurRadius: 10,
          offset: const Offset(0, 5),
        ),
      ],
    ),
  );

  void _handleResend() async {
    if (!_canResend) return; // Nếu đang đếm ngược thì không cho bấm

    _showGetXSnackbar(
      title: "Thông báo",
      message: "Đang gửi lại mã...",
      color: Colors.blueAccent,
      icon: Icons.refresh,
    );

    // Dùng đúng endpoint theo flow: quên mật khẩu hoặc đăng ký
    final bool success = widget.isForgotPassword
        ? (await ForgotPasswordService.sendOtp(widget.email)).$1
        : await OtpService.resendOtp(widget.email);

    if (success) {
      _showGetXSnackbar(
        title: "Thành công",
        message: "Mã mới đã được gửi!",
        color: Colors.green,
        icon: Icons.check_circle_outline,
      );
      _startTimer(); // Gửi thành công => bắt đầu đếm ngược lại 60s
    } else {
      _showGetXSnackbar(
        title: "Thất bại",
        message: "Gửi lại mã thất bại!",
        color: Colors.red,
        icon: Icons.error_outline,
      );
    }
  }

  void _handleVerify() async {
    if (pinController.text.length < 6) return;
    setState(() => _isLoading = true);

    final bool isSuccess = widget.isForgotPassword
        ? (await ForgotPasswordService.verifyOtp(
                widget.email, pinController.text))
            .$1
        : await OtpService.verifyOtp(widget.email, pinController.text);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (isSuccess) {
      // Đóng snackbar trước để không chặn điều hướng
      Get.closeAllSnackbars();

      // Hiện thông báo thành công
      _showGetXSnackbar(
        title: "Thành công",
        message: "Xác thực thành công!",
        color: Colors.green,
        icon: Icons.check_circle_outline,
      );

      // Đợi 0.3s rồi pop (Get.closeAllSnackbars ở trên đã đóng)
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        Get.back(result: true);
      }
    } else {
      _showGetXSnackbar(
        title: "Lỗi xác thực",
        message: "Mã OTP không đúng hoặc đã hết hạn",
        color: Colors.red,
        icon: Icons.lock_reset,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFDECFE), Color(0xFFE0E7FF), Colors.white],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 5, top: 10),
                child: IconButton(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    const Text(
                      "Xác thực qua Email",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Mã OTP đã được gửi tới: ${widget.email}",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.black.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),

              Center(
                child: Pinput(
                  length: 6,
                  controller: pinController,
                  defaultPinTheme: defaultPinTheme,
                  focusedPinTheme: defaultPinTheme.copyWith(
                    decoration: defaultPinTheme.decoration!.copyWith(
                      border: Border.all(
                        color: const Color(0xFF1D12B2),
                        width: 2,
                      ),
                    ),
                  ),
                  onCompleted: (pin) => _handleVerify(),
                ),
              ),

              const SizedBox(height: 25),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Row(
                  children: [
                    const Text("Chưa nhận được mã? "),
                    GestureDetector(
                      onTap: _canResend ? _handleResend : null,
                      child: Text(
                        _canResend ? "Gửi lại" : "Gửi lại sau (${_start}s)",
                        style: TextStyle(
                          color: _canResend ? Colors.blue : Colors.grey,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              Padding(
                padding: const EdgeInsets.only(left: 30, right: 30, bottom: 40),
                child: SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleVerify,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D12B2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 5,
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            "Xác nhận",
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
