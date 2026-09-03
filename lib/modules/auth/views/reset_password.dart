import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/forgot_password_service.dart';
import 'login.dart';

class ResetPasswordPage extends StatefulWidget {
  final String email;
  const ResetPasswordPage({super.key, required this.email});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _passController = TextEditingController();
  final _confirmPassController = TextEditingController();
  bool _isLoading = false;

  bool _isObscurePass = true;
  bool _isObscureConfirmPass = true;

  // Hàm xử lý đặt lại mật khẩu
  void _handleReset() async {
    final pass = _passController.text;
    final confirmPass = _confirmPassController.text;

    // Validate phía client 
    if (pass.isEmpty || confirmPass.isEmpty) {
      _showSnackbar("Thông báo", "Vui lòng nhập đầy đủ mật khẩu!",
          Colors.orange, Icons.warning_amber_rounded);
      return;
    }
    if (pass.length < 6) {
      _showSnackbar("Bảo mật", "Mật khẩu mới phải có ít nhất 6 ký tự!",
          Colors.orange, Icons.lock_outline);
      return;
    }
    if (pass != confirmPass) {
      _showSnackbar("Lỗi xác nhận", "Mật khẩu xác nhận không trùng khớp!",
          Colors.red, Icons.password_rounded);
      return;
    }

    // Ẩn bàn phím để giải phóng tài nguyên UI
    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    final (success, message) =
        await ForgotPasswordService.resetPassword(widget.email, pass);

    setState(() => _isLoading = false);

    if (success) {
      _showSnackbar(
        "Thành công",
        message,
        Colors.green,
        Icons.check_circle_outline,
      );

      // Đợi hiệu ứng Snackbar rồi chuyển về Đăng nhập
      await Future.delayed(const Duration(seconds: 1));
      Get.offAll(() => const LoginPage());
    } else {
      _showSnackbar("Thất bại", message, Colors.red, Icons.error_outline);
    }
  }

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

  Widget _buildPasswordField({
    required String hint,
    required TextEditingController controller,
    required bool isObscure,
    required VoidCallback onToggleVisibility,
  }) {
    return Container(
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
        controller: controller,
        obscureText: isObscure,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.grey),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 25,
            vertical: 20,
          ),
          suffixIcon: IconButton(
            icon: Icon(
              isObscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: Colors.grey[600],
            ),
            onPressed: onToggleVisibility,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: const BorderSide(color: Color(0xFF1D12B2), width: 1.5),
          ),
        ),
      ),
    );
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                ),
                const SizedBox(height: 40),
                const Text(
                  "Đặt lại mật khẩu",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  "Tạo mật khẩu mới cho tài khoản: ${widget.email}",
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 40),

                // Ô nhập mật khẩu mới
                _buildPasswordField(
                  hint: "Mật khẩu mới",
                  controller: _passController,
                  isObscure: _isObscurePass,
                  onToggleVisibility: () =>
                      setState(() => _isObscurePass = !_isObscurePass),
                ),

                const SizedBox(height: 20),

                // Ô xác nhận mật khẩu
                _buildPasswordField(
                  hint: "Xác nhận mật khẩu",
                  controller: _confirmPassController,
                  isObscure: _isObscureConfirmPass,
                  onToggleVisibility: () => setState(
                      () => _isObscureConfirmPass = !_isObscureConfirmPass),
                ),

                const Spacer(),

                // Nút Hoàn tất
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleReset,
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
                            "Hoàn tất",
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
