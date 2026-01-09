import 'package:flutter/material.dart';
import 'package:get/get.dart';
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

  // Hàm xử lý đặt lại mật khẩu
  void _handleReset() async {
    final pass = _passController.text;
    final confirmPass = _confirmPassController.text;

    // Validate nhanh
    if (pass.isEmpty || confirmPass.isEmpty) return;
    if (pass != confirmPass) return;

    // Ẩn bàn phím để giải phóng tài nguyên UI
    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      // Giả sử gọi API Python Backend qua Ngrok tại đây
      // await ApiService.updatePassword(widget.email, pass);

      setState(() => _isLoading = false);

      // Hiển thị Snackbar qua GetX
      Get.snackbar(
        "Thành công",
        "Cập nhật mật khẩu mới thành công!",
        backgroundColor: Colors.green.withOpacity(0.9),
        colorText: Colors.white,
      );

      // Đợi hiệu ứng Snackbar và bàn phím xong xuôi (1 giây)
      await Future.delayed(const Duration(milliseconds: 1000));

      // Chuyển trang
      Get.offAll(() => const LoginPage());
    } catch (e) {
      setState(() => _isLoading = false);
      Get.snackbar("Lỗi", "Không thể cập nhật mật khẩu");
    }
  }

  // Widget dùng chung cho TextField để giữ giao diện đồng nhất
  Widget _buildPasswordField({
    required String hint,
    required TextEditingController controller,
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
        obscureText: true,
        decoration: InputDecoration(
          hintText: hint,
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
                ),

                const SizedBox(height: 20),

                // Ô xác nhận mật khẩu
                _buildPasswordField(
                  hint: "Xác nhận mật khẩu",
                  controller: _confirmPassController,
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
