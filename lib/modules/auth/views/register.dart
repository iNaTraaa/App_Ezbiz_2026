import 'package:ezbiz/modules/auth/views/login.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:icon_animated/icon_animated.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../home/views/home_page.dart';
import '../../../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/otp_service.dart';
import './otp_screen.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  _RegisterPageState createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passController = TextEditingController();
  final _confirmPassController = TextEditingController(); // THAY THẾ MST
  final _authService = AuthService();

  bool _isLoading = false;
  bool _isSuccess = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passController.dispose();
    _confirmPassController.dispose(); // CẬP NHẬT
    super.dispose();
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
      duration: const Duration(seconds: 3),
    );
  }

  void _handleRegister() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passController.text;
    final confirmPassword = _confirmPassController.text;

    // 1. Kiểm tra tính hợp lệ cơ bản
    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      _showGetXSnackbar(
        title: "Thông báo",
        message: "Vui lòng nhập đầy đủ thông tin!",
        color: Colors.orange,
        icon: Icons.warning_amber_rounded,
      );
      return;
    }

    // Kiểm tra định dạng Email
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(email)) {
      _showGetXSnackbar(
        title: "Lỗi định dạng",
        message: "Email không đúng định dạng!",
        color: Colors.redAccent,
        icon: Icons.email_outlined,
      );
      return;
    }

    // Kiểm tra độ dài mật khẩu
    if (password.length < 6) {
      _showGetXSnackbar(
        title: "Bảo mật",
        message: "Mật khẩu phải có ít nhất 6 ký tự!",
        color: Colors.orange,
        icon: Icons.lock_outline,
      );
      return;
    }

    // 2. KIỂM TRA MẬT KHẨU TRÙNG KHỚP (MỚI)
    if (password != confirmPassword) {
      _showGetXSnackbar(
        title: "Lỗi xác nhận",
        message: "Mật khẩu xác nhận không trùng khớp!",
        color: Colors.redAccent,
        icon: Icons.password_rounded,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // BƯỚC MỚI: KIỂM TRA EMAIL TRÊN FIREBASE TRƯỚC
      bool isEmailExist = await _authService.checkEmailExists(email);

      if (isEmailExist) {
        setState(() => _isLoading = false);
        _showGetXSnackbar(
          title: "Email đã tồn tại",
          message: "Email này đã được đăng ký bởi người khác.",
          color: Colors.redAccent,
          icon: Icons.error_outline,
        );
        return;
      }

      // BƯỚC 1: Gửi mã OTP
      bool otpSent = await OtpService.resendOtp(email);

      if (otpSent) {
        setState(() => _isLoading = false);

        // BƯỚC 2: Chuyển sang màn hình OTP
        final bool? isVerified = await Get.to<bool>(
          () => OtpScreen(email: email),
        );

        if (isVerified == true) {
          setState(() => _isLoading = true);

          // BƯỚC 3: Đăng ký Firebase chính thức (Bỏ MST)
          UserModel newUser = UserModel(fullName: name, email: email, mst: "");
          String result = await _authService.register(newUser, password);

          if (result == "Đăng ký thành công!" || result == "SUCCESS") {
            setState(() {
              _isLoading = false;
              _isSuccess = true;
            });

            _showGetXSnackbar(
              title: "Thành công",
              message: "Xác thực và đăng ký tài khoản thành công!",
              color: Colors.green,
              icon: Icons.check_circle_outline,
            );

            Future.delayed(const Duration(milliseconds: 1500), () {
              if (mounted) Get.offAll(() => const LoginPage());
            });
          } else {
            setState(() => _isLoading = false);
            _showGetXSnackbar(
              title: "Thất bại",
              message: result,
              color: Colors.red,
              icon: Icons.error_outline,
            );
          }
        } else {
          setState(() => _isLoading = false);
        }
      } else {
        setState(() => _isLoading = false);
        _showGetXSnackbar(
          title: "Lỗi",
          message: "Không thể gửi mã OTP. Vui lòng thử lại sau!",
          color: Colors.redAccent,
          icon: Icons.mail_lock_outlined,
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showGetXSnackbar(
        title: "Lỗi hệ thống",
        message: "Đã xảy ra lỗi không mong muốn!",
        color: Colors.grey,
        icon: Icons.cloud_off,
      );
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      UserCredential? userCredential = await _authService.signInWithGoogle();
      if (userCredential != null) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_token', userCredential.user?.uid ?? "");
        await prefs.setBool('is_logged_in', true);

        setState(() => _isLoading = false);
        _showGetXSnackbar(
          title: "Thành công",
          message: "Tiếp tục với Google thành công!",
          color: Colors.green,
          icon: Icons.account_circle,
        );

        Future.delayed(const Duration(milliseconds: 800), () {
          Get.offAll(() => const HomePage());
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showGetXSnackbar(
        title: "Lỗi Google",
        message: "Không thể kết nối với tài khoản Google",
        color: Colors.red,
        icon: Icons.g_mobiledata,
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
            colors: [Color(0xFFFDFCFE), Color(0xFFE2E7FF)],
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 50),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                  onPressed: () => Get.back(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 35),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chưa có tài khoản ?',
                      style: GoogleFonts.poppins(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Vui lòng đăng kí tài khoản của bạn ở đây',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF5A79E5), Color(0xFF4A68D4)],
                  ),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(54),
                    topRight: Radius.circular(54),
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 30,
                  vertical: 40,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      if (_isSuccess)
                        Column(
                          children: [
                            const SizedBox(height: 40),
                            IconAnimated(
                              color: Colors.green,
                              active: _isSuccess,
                              size: 100,
                              iconType: IconType.check,
                            ),
                          ],
                        )
                      else ...[
                        _buildTextField(
                          hint: 'Họ tên',
                          controller: _nameController,
                        ),
                        const SizedBox(height: 15),
                        _buildTextField(
                          hint: 'Email',
                          controller: _emailController,
                        ),
                        const SizedBox(height: 15),
                        // THAY THẾ MST BẰNG XÁC NHẬN MẬT KHẨU
                        _buildTextField(
                          hint: 'Mật khẩu',
                          controller: _passController,
                          isObscure: true,
                        ),
                        const SizedBox(height: 15),
                        _buildTextField(
                          hint: 'Xác nhận mật khẩu',
                          controller: _confirmPassController,
                          isObscure: true,
                        ),
                        const SizedBox(height: 15),
                        Align(
                          alignment: Alignment.center,
                          child: GestureDetector(
                            onTap: () => Get.back(),
                            child: RichText(
                              text: TextSpan(
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                                children: [
                                  const TextSpan(text: 'Bạn đã có tài khoản? '),
                                  TextSpan(
                                    text: 'Đăng nhập',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        _buildMainButton(),
                        const SizedBox(height: 40),
                        _buildGoogleButton(),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String hint,
    required TextEditingController controller,
    bool isObscure = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: isObscure,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.poppins(color: Colors.grey[400]),
        filled: true,
        fillColor: const Color(0xFFFDFCFE),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 25,
          vertical: 20,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildMainButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _handleRegister,
      child: Container(
        width: double.infinity,
        height: 60,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF2D1F3D), Color(0xFF141E16)],
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Center(
          child: _isLoading
              ? const CircularProgressIndicator(color: Colors.white)
              : Text(
                  'Đăng kí',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildGoogleButton() {
    return InkWell(
      onTap: _isLoading ? null : _handleGoogleSignIn,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        width: double.infinity,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.network(
              'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Google_%22G%22_logo.svg/1200px-Google_%22G%22_logo.svg.png',
              height: 25,
            ),
            const SizedBox(width: 15),
            Text(
              'Tiếp tục với Google',
              style: GoogleFonts.poppins(
                color: Colors.black87,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
