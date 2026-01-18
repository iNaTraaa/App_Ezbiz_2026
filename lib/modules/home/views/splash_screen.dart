import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/auth/views/login.dart';

// Màn hình khởi động - hiển thị logo và kiểm tra trạng thái đăng nhập
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // Gọi hàm kiểm tra trạng thái đăng nhập
    _checkLoginStatus();
  }

  // Hàm kiểm tra xem người dùng đã đăng nhập chưa
  void _checkLoginStatus() async {
    // Chờ 1 giây để hiển thị logo
    await Future.delayed(const Duration(seconds: 1));

    // Khởi tạo SharedPreferences để đọc token đã lưu
    SharedPreferences prefs = await SharedPreferences.getInstance();

    // Lấy token và trạng thái đăng nhập đã lưu
    String? token = prefs.getString('user_token');
    bool isLoggedIn = prefs.getBool('is_logged_in') ?? false;

    // Kiểm tra điều kiện tự động đăng nhập
    if (token != null && isLoggedIn) {
      // Nếu đã có token và đang ở trạng thái đăng nhập, vào thẳng MainPage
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
