import 'package:ezbiz/modules/auth/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/auth/views/login.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  // Hàm xử lý đăng xuất
  void _handleLogout() async {
    // Đăng xuất Firebase Auth
    await AuthService().signOut();

    // Khởi tạo SharedPreferences để thao tác với bộ nhớ máy
    SharedPreferences prefs = await SharedPreferences.getInstance();

    // Xóa toàn bộ dữ liệu đã lưu (Token, trạng thái login)
    await prefs.clear();

    // Xóa tất cả controller để reset dữ liệu
    Get.deleteAll(force: true);
    Get.put(AuthController(), permanent: true);

    // Chuyển hướng về trang Login và xóa sạch lịch sử các trang trước đó
    Get.offAll(() => const LoginPage());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home Page'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            onPressed: () {
              _showLogoutDialog(context);
            },
          ),
        ],
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'hẹ hẹ hẹ',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 20),
            Text('Chào mừng bạn đã quay trở lại!'),
          ],
        ),
      ),
    );
  }
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Xác nhận"),
          content: const Text("Bạn có chắc chắn muốn đăng xuất không?"),
          actions: [
            TextButton(
              child: const Text("Hủy"),
              onPressed: () => Navigator.of(context).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                Navigator.of(context).pop(); 
                _handleLogout(); 
              },
              child: const Text(
                "Đăng xuất",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }
}
