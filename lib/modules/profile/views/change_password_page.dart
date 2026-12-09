import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _oldPassController = TextEditingController();
  final _newPassController = TextEditingController();
  final _confirmPassController = TextEditingController();
  bool _isLoading = false;
  bool _isObscureOld = true;
  bool _isObscureNew = true;
  bool _isObscureConfirm = true;

  @override
  void dispose() {
    _oldPassController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  // Hàm xử lý đổi mật khẩu
  Future<void> _handleChangePassword() async {
    final oldPass = _oldPassController.text.trim();
    final newPass = _newPassController.text.trim();
    final confirmPass = _confirmPassController.text.trim();
    if (oldPass.isEmpty || newPass.isEmpty || confirmPass.isEmpty) {
      Get.snackbar('Lỗi', 'Vui lòng nhập đầy đủ thông tin',
          backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }
    if (newPass.length < 6) {
      Get.snackbar('Lỗi', 'Mật khẩu mới phải từ 6 ký tự',
          backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }
    if (newPass != confirmPass) {
      Get.snackbar('Lỗi', 'Mật khẩu xác nhận không khớp',
          backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }
    setState(() => _isLoading = true);
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? jwtToken = prefs.getString('user_token');
      if (jwtToken == null || jwtToken.isEmpty) {
        Get.snackbar('Lỗi', 'Phiên làm việc hết hạn, vui lòng đăng nhập lại.',
            backgroundColor: Colors.red, colorText: Colors.white);
        setState(() => _isLoading = false);
        return;
      }

      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/auth/change-password"),
        headers: {
          ...AppConfig.headers,
          "Authorization": "Bearer $jwtToken",
        },
        body: jsonEncode({
          "oldPassword": oldPass,
          "newPassword": newPass,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        Get.snackbar('Thành công', 'Đổi mật khẩu thành công',
            backgroundColor: Colors.green, colorText: Colors.white);
        Navigator.of(context).pop();
      } else {
        final errorMsg = data['detail'] ?? 'Lỗi thay đổi mật khẩu';
        Get.snackbar('Lỗi', errorMsg,
            backgroundColor: Colors.red, colorText: Colors.white);
      }
    } catch (e) {
      Get.snackbar('Lỗi', e.toString(),
          backgroundColor: Colors.red, colorText: Colors.white);
    }
    setState(() => _isLoading = false);
  }

  // Giao diện đổi mật khẩu
  @override
  Widget build(BuildContext context) {
    final primaryColor = const Color(0xFF2211C2);
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: const Text('Đổi mật khẩu'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 0, horizontal: 0),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildPasswordField(
                  controller: _oldPassController,
                  label: 'Mật khẩu cũ',
                  isObscure: _isObscureOld,
                  onToggle: () =>
                      setState(() => _isObscureOld = !_isObscureOld),
                ),
                const SizedBox(height: 18),
                _buildPasswordField(
                  controller: _newPassController,
                  label: 'Mật khẩu mới',
                  isObscure: _isObscureNew,
                  onToggle: () =>
                      setState(() => _isObscureNew = !_isObscureNew),
                ),
                const SizedBox(height: 18),
                _buildPasswordField(
                  controller: _confirmPassController,
                  label: 'Xác nhận mật khẩu mới',
                  isObscure: _isObscureConfirm,
                  onToggle: () =>
                      setState(() => _isObscureConfirm = !_isObscureConfirm),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleChangePassword,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                                strokeWidth: 3, color: Colors.white),
                          )
                        : const Text('Đổi mật khẩu',
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Giao diện các field đổi mật khẩu
  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool isObscure,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: controller,
      obscureText: isObscure,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontWeight: FontWeight.w500),
        filled: true,
        fillColor: const Color(0xFFF4F6FB),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        suffixIcon: IconButton(
          icon: Icon(isObscure ? Icons.visibility_off : Icons.visibility,
              color: Colors.grey[600]),
          onPressed: onToggle,
        ),
      ),
      style: const TextStyle(fontSize: 16),
    );
  }
}
