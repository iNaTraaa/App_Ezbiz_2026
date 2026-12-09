import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/forgot_password_service.dart';
import 'otp_screen.dart';
import 'reset_password.dart';
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailController = TextEditingController();
  bool _isLoading = false;

  void _showSnackbar(String title, String message, Color color, IconData icon) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: color.withOpacity(0.9),
      colorText: Colors.white,
      icon: Icon(icon, color: Colors.white),
    );
  }

  void _handleSendOtp() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !GetUtils.isEmail(email)) {
      _showSnackbar(
        "Thông báo",
        "Vui lòng nhập email hợp lệ!",
        Colors.orange,
        Icons.warning,
      );
      return;
    }

    setState(() => _isLoading = true);

    // Flow mới: server tự kiểm tra email tồn tại, không cần check-email trước
    final (sent, message) = await ForgotPasswordService.sendOtp(email);
    setState(() => _isLoading = false);

    if (sent) {
      // Đóng snackbar trước để không chặn
      Get.closeAllSnackbars();

      // Hiện thông báo thành công để user biết OTP đang được gửi về email
      _showSnackbar(
        "Thành công",
        "Mã OTP đã được gửi. Vui lòng kiểm tra email!",
        Colors.green,
        Icons.check_circle_outline,
      );

      // Chờ 0.5s để user kịp thấy thông báo trước khi chuyển trang
      await Future.delayed(const Duration(milliseconds: 500));

      // Kiểm tra widget còn mounted trước khi điều hướng
      if (!mounted) return;

      // Đóng snackbar trước khi điều hướng
      Get.closeAllSnackbars();

      // Chuyển sang OTP Screen và đợi xác thực thành công
      final bool? isVerified = await Get.to(
        () => OtpScreen(email: email, isForgotPassword: true),
        transition: Transition.rightToLeftWithFade,
        duration: const Duration(milliseconds: 300),
      );

      // Kiểm tra vẫn mounted sau khi trở về từ OtpScreen
      if (!mounted) return;

      if (isVerified == true) {
        // Nếu xác thực OTP đúng, chuyển sang trang đổi mật khẩu mới
        Get.to(
          () => ResetPasswordPage(email: email),
          transition: Transition.rightToLeftWithFade,
          duration: const Duration(milliseconds: 300),
        );
      }
    } else {
      // Hiển thị lỗi từ server (email không tồn tại / spam 60s ...)
      _showSnackbar(
        "Lỗi",
        message,
        Colors.red,
        Icons.error,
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
                      "Quên mật khẩu",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Vui lòng nhập Email để nhận mã xác thực đặt lại mật khẩu",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.black.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _emailController,
                    decoration: InputDecoration(
                      hintText: "Email",
                      hintStyle: const TextStyle(color: Colors.grey),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 25,
                        vertical: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: const BorderSide(
                          color: Color(0xFF1D12B2),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              const Spacer(),

              Padding(
                padding: const EdgeInsets.only(left: 30, right: 30, bottom: 40),
                child: SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleSendOtp,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1D12B2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 5,
                      shadowColor: Colors.black.withOpacity(0.5),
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
