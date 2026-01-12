import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/auth/views/login.dart';
import '../../home/views/home_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // Chỉ cần gọi duy nhất hàm này để xử lý điều hướng
    _checkLoginStatus();
  }

  void _checkLoginStatus() async {
    // Chờ 2 giây để hiển thị tên app
    await Future.delayed(const Duration(seconds: 1));

    // Khởi tạo SharedPreferences để đọc dữ liệu
    SharedPreferences prefs = await SharedPreferences.getInstance();

    // Đọc Token và trạng thái đã lưu
    String? token = prefs.getString('user_token');
    bool isLoggedIn = prefs.getBool('is_logged_in') ?? false;

    // Kiểm tra điều kiện tự động đăng nhập
    if (token != null && isLoggedIn) {
      // Nếu đã có token và đang ở trạng thái đăng nhập, vào thẳng HomePage
      Get.offAll(() => const MainPage());
    } else {
      // Nếu không thỏa mãn, chuyển sang trang Login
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
