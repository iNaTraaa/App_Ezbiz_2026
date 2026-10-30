import 'package:ezbiz/core/services/network_controller.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/auth/views/login.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  // Kiểm tra trạng thái đăng nhập cục bộ qua SharedPreferences
  void _checkLoginStatus() async {
    await Future.delayed(const Duration(seconds: 1));

    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('user_token');
    bool isLoggedIn = prefs.getBool('is_logged_in') ?? false;

    // Bật hiển thị thông báo mạng sau khi kết thúc SplashScreen
    if (Get.isRegistered<NetworkController>()) {
      Get.find<NetworkController>().enableAfterSplash();
    }

    if (token != null && isLoggedIn) {
      // Kiểm tra nếu tài khoản đã bị khóa trong AuthController
      if (Get.isRegistered<AuthController>()) {
        final auth = Get.find<AuthController>();
        if (auth.currentUser.value != null &&
            auth.currentUser.value!.isActive == false) {
          auth.showAccountLockedDialog();
          return;
        }
      }

      // Reload dữ liệu đơn hàng sau khi đăng nhập thành công
      if (Get.isRegistered<OrderHistoryController>()) {
        Get.find<OrderHistoryController>().reloadAfterLogin();
      }

      Get.offAll(() => const MainPage());
    } else {
      Get.offAll(() => const LoginPage());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF004AAD), Color(0xFF040E3B)],
          ),
        ),
        child: Center(
          child: Text(
            'EZBIZ',
            style: GoogleFonts.skranji(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: 2,
            ),
          ),
        ),
      ),
    );
  }
}
