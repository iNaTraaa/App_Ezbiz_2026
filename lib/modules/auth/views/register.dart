import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:ezbiz/modules/auth/views/login.dart';
import 'package:ezbiz/modules/home/views/main_page.dart';
// import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:icon_animated/icon_animated.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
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
  final _confirmPassController = TextEditingController();
  final _authService = AuthService();

  bool _isLoading = false;
  bool _isSuccess = false;

  // Biến trạng thái ẩn/hiện mật khẩu
  bool _isObscurePass = true;
  bool _isObscureConfirmPass = true;

  // Loại hình kinh doanh: 'grocery' (Tạp hóa) hoặc 'fnb' (FnB)
  String _selectedBusinessType = 'grocery';

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passController.dispose();
    _confirmPassController.dispose();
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

    if (password.length < 6) {
      _showGetXSnackbar(
        title: "Bảo mật",
        message: "Mật khẩu phải có ít nhất 6 ký tự!",
        color: Colors.orange,
        icon: Icons.lock_outline,
      );
      return;
    }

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

      bool otpSent = await OtpService.resendOtp(email);
      if (otpSent) {
        setState(() => _isLoading = false);
        final bool? isVerified =
            await Get.to<bool>(() => OtpScreen(email: email));

        if (isVerified == true) {
          setState(() => _isLoading = true);
          UserModel newUser = UserModel(
            fullName: name,
            email: email,
            mst: "",
            businessType: _selectedBusinessType,
          );

          // Debug: kiểm tra giá trị businessType trước khi gửi (dùng debugPrint)
          // debugPrint('[Register] _selectedBusinessType: $_selectedBusinessType');
          // debugPrint(
          //     '[Register] user.businessType: ${newUser.businessType}');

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
                icon: Icons.error_outline);
          }
        }
      } else {
        setState(() => _isLoading = false);
        _showGetXSnackbar(
            title: "Lỗi",
            message: "Không thể gửi mã OTP!",
            color: Colors.redAccent,
            icon: Icons.mail_lock_outlined);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showGetXSnackbar(
          title: "Lỗi hệ thống",
          message: "Đã xảy ra lỗi!",
          color: Colors.redAccent,
          icon: Icons.cloud_off);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      bool success = await _authService.signInWithGoogle();
      if (success) {
        // Cập nhật thông tin tài khoản trong AuthController
        if (Get.isRegistered<AuthController>()) {
          final isValid = await Get.find<AuthController>().checkLoginStatus();
          if (!isValid) {
            setState(() => _isLoading = false);
            return;
          }
        }

        // Reload dữ liệu đơn hàng sau khi đăng nhập thành công
        if (Get.isRegistered<OrderHistoryController>()) {
          Get.find<OrderHistoryController>().reloadAfterLogin();
        }

        setState(() => _isLoading = false);
        Get.offAll(() => const MainPage());
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      resizeToAvoidBottomInset: true, // Đẩy bàn phím (tránh mất field nhập)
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
              // Nút Back
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.black, size: 20),
                    onPressed: () => Get.back(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Tiêu đề
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 35),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tạo tài khoản',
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

              SizedBox(height: screenHeight * 0.05),

              // Khối Form màu xanh
              Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  minHeight: screenHeight * 0.75,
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 30, vertical: 40),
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
                          const SizedBox(height: 20),
                          Text("Thành công!",
                              style: GoogleFonts.poppins(
                                  color: Colors.white, fontSize: 18)),
                        ],
                      )
                    else ...[
                      _buildTextField(
                        hint: 'Họ tên',
                        controller: _nameController,
                        icon: Icons.person_outline,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 15),
                      _buildTextField(
                        hint: 'Email',
                        controller: _emailController,
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 15),
                      _buildTextField(
                        hint: 'Mật khẩu',
                        controller: _passController,
                        icon: Icons.lock_outline,
                        isObscure: _isObscurePass,
                        isPasswordField: true,
                        onToggleVisibility: () =>
                            setState(() => _isObscurePass = !_isObscurePass),
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 15),
                      _buildTextField(
                        hint: 'Xác nhận mật khẩu',
                        controller: _confirmPassController,
                        icon: Icons.verified_user_outlined,
                        isObscure: _isObscureConfirmPass,
                        isPasswordField: true,
                        onToggleVisibility: () => setState(() =>
                            _isObscureConfirmPass = !_isObscureConfirmPass),
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _handleRegister(),
                      ),
                      const SizedBox(height: 15),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          ' Chọn loại hình kinh doanh',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildBusinessTypeSelector(),
                      const SizedBox(height: 20),
                      // Chuyển sang đăng nhập
                      GestureDetector(
                        onTap: () => Get.back(),
                        child: RichText(
                          text: TextSpan(
                            style: GoogleFonts.poppins(
                                color: Colors.white, fontSize: 13),
                            children: [
                              const TextSpan(text: 'Bạn đã có tài khoản? '),
                              TextSpan(
                                text: 'Đăng nhập',
                                style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    decoration: TextDecoration.underline),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      _buildMainButton(),
                      const SizedBox(height: 30),
                      _buildGoogleButton(),
                      const SizedBox(height: 30),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Hàm build TextField
  Widget _buildTextField({
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    bool isObscure = false,
    bool isPasswordField = false,
    VoidCallback? onToggleVisibility,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextField(
      controller: controller,
      obscureText: isObscure,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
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

  // Widget chọn 1 trong 2 loại hình kinh doanh
  Widget _buildBusinessTypeSelector() {
    return Row(
      children: [
        Expanded(
          child: _buildBusinessTypeOption(
            value: 'grocery',
            label: 'Tạp hóa',
            icon: Icons.storefront_outlined,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildBusinessTypeOption(
            value: 'fnb',
            label: 'FnB (Ăn uống)',
            icon: Icons.restaurant_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildBusinessTypeOption({
    required String value,
    required String label,
    required IconData icon,
  }) {
    final bool isSelected = _selectedBusinessType == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedBusinessType = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 56,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2D1F3D) : const Color(0xFFFDFCFE),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: isSelected ? Colors.white : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : Colors.grey[600],
              size: 20,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.poppins(
                  color: isSelected ? Colors.white : Colors.grey[600],
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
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
              colors: [Color(0xFF2D1F3D), Color(0xFF141E16)]),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 5))
          ],
        ),
        child: Center(
          child: _isLoading
              ? const CircularProgressIndicator(color: Colors.white)
              : Text('Đăng kí',
                  style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600)),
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
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 5))
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'lib/assets/images/gg-logo.png',
              height: 25,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.account_circle),
            ),
            const SizedBox(width: 15),
            Text('Tiếp tục với Google',
                style: GoogleFonts.poppins(
                    color: Colors.black87,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
