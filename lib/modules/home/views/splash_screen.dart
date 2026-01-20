import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
      // Kiểm tra xem user còn tồn tại trên Firebase không
      try {
        final currentUser = FirebaseAuth.instance.currentUser;
        if (currentUser != null) {
          // Reload để verify user còn tồn tại trên server
          await currentUser.reload();

          // Reload dữ liệu đơn hàng sau khi xác nhận user hợp lệ
          if (Get.isRegistered<OrderHistoryController>()) {
            Get.find<OrderHistoryController>().reloadAfterLogin();
          }

          // Nếu reload thành công, vào MainPage
          Get.offAll(() => const MainPage());
        } else {
          // Không có user, xóa session và về Login
          await _clearSessionAndGoToLogin(prefs);
        }
      } catch (e) {
        // User đã bị xóa hoặc lỗi khác, xóa session và về Login
        print("User không còn tồn tại: $e");
        await _clearSessionAndGoToLogin(prefs);
      }
    } else {
      // Nếu không thỏa mãn, chuyển sang trang Login
      Get.offAll(() => const LoginPage());
    }
  }

  // Xóa session và chuyển về trang Login
  Future<void> _clearSessionAndGoToLogin(SharedPreferences prefs) async {
    await prefs.remove('user_token');
    await prefs.setBool('is_logged_in', false);
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    Get.offAll(() => const LoginPage());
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
