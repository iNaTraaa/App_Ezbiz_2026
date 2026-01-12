import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:get/get.dart';
import '../services/auth_service.dart';
import 'register.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'forget_password.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  bool _isLoading = false;

  // Biến trạng thái ẩn/hiện mật khẩu
  bool _isObscurePass = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // --- Giữ nguyên các hàm xử lý logic của bạn ---
  void _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _showGetXSnackbar(
        title: "Thông báo",
        message: "Vui lòng nhập đầy đủ Email và Mật khẩu",
        color: Colors.orange,
        icon: Icons.warning_amber_rounded,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? result = await _authService.login(email, password);
      if (result == "success") {
        await _saveSessionAndNavigate();
      } else {
        setState(() => _isLoading = false);
        _showGetXSnackbar(
          title: "Đăng nhập thất bại",
          message: "Email hoặc mật khẩu không chính xác!",
          color: Colors.red,
          icon: Icons.error_outline,
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showGetXSnackbar(
        title: "Lỗi hệ thống",
        message: "Không thể kết nối tới máy chủ!",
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
        await _saveSessionAndNavigate();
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

  Future<void> _saveSessionAndNavigate() async {
    final user = FirebaseAuth.instance.currentUser;
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_token', user?.uid ?? "");
    await prefs.setBool('is_logged_in', true);
    setState(() => _isLoading = false);
    _showGetXSnackbar(
      title: "Thành công",
      message: "Chào mừng bạn quay trở lại!",
      color: Colors.green,
      icon: Icons.check_circle_outline,
    );
    Future.delayed(const Duration(milliseconds: 800), () {
      Get.offAll(() => const MainPage());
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
      duration: const Duration(seconds: 3),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Container(
        width: double.infinity,
        height: screenHeight,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFDFCFE), Color(0xFFE2E7FF)],
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 50),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 25),
                child: Align(
                  alignment: Alignment.topRight,
                  child: GestureDetector(
                    onTap: () => Get.to(() => const RegisterPage()),
                    child: Text(
                      'Đăng kí',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 40),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 35),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đăng Nhập',
                        style: GoogleFonts.poppins(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Vui lòng đăng nhập tài khoản của bạn ở đây',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: screenHeight * 0.08),
              Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  minHeight: screenHeight * 0.7,
                ),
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
                padding: const EdgeInsets.only(
                  left: 30,
                  right: 30,
                  top: 50,
                  bottom: 30,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Ô Email có thêm Icon
                    _buildTextField(
                      hint: 'Email',
                      controller: _emailController,
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 20),
                    // Ô Mật khẩu có nút ẩn/hiện và Icon
                    _buildTextField(
                      hint: 'Mật khẩu',
                      controller: _passwordController,
                      icon: Icons.lock_outline,
                      isObscure: _isObscurePass,
                      isPasswordField: true,
                      onToggleVisibility: () {
                        setState(() => _isObscurePass = !_isObscurePass);
                      },
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _handleLogin(),
                    ),
                    const SizedBox(height: 15),
                    Align(
                      alignment: Alignment.centerRight,
                      child: GestureDetector(
                        onTap: () => Get.to(() => const ForgotPasswordPage()),
                        child: Text(
                          'Quên mật khẩu ?',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 40),
                    _buildMainButton(),
                    const SizedBox(height: 40),
                    _buildGoogleButton(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Cập nhật hàm build TextField đồng bộ với RegisterPage
  Widget _buildTextField({
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    bool isObscure = false,
    bool isPasswordField = false,
    VoidCallback? onToggleVisibility,
    TextInputType keyboardType = TextInputType.text,
    // THÊM 2 THUỘC TÍNH NÀY:
    TextInputAction textInputAction =
        TextInputAction.next, // Mặc định là nút "Next"
    ValueChanged<String>? onSubmitted, // Hàm chạy khi nhấn Enter
  }) {
    return TextField(
      controller: controller,
      obscureText: isObscure,
      keyboardType: keyboardType,
      textInputAction: textInputAction, // Gán hành động bàn phím
      onSubmitted: onSubmitted, // Gán sự kiện nhấn Enter
      style: const TextStyle(color: Colors.black),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: Colors.grey[400], size: 22),
        suffixIcon: isPasswordField
            ? IconButton(
                icon: Icon(
                  isObscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: Colors.grey[400],
                  size: 22,
                ),
                onPressed: onToggleVisibility,
              )
            : null,
        hintStyle: GoogleFonts.poppins(color: Colors.grey[400]),
        filled: true,
        fillColor: const Color(0xFFFDFCFE),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 25, vertical: 20),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildMainButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _handleLogin,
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
              ? const SizedBox(
                  height: 25,
                  width: 25,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 3,
                  ),
                )
              : Text(
                  'Đăng Nhập',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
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
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Image.network(
              'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Google_%22G%22_logo.svg/1200px-Google_%22G%22_logo.svg.png',
              height: 25,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.account_circle),
            ),
            const Expanded(
              child: Center(
                child: Text(
                  'Tiếp tục với Google',
                  style: TextStyle(
                    color: Colors.black87,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const Icon(Icons.arrow_forward, color: Colors.black),
          ],
        ),
      ),
    );
  }
}
