import 'package:ezbiz/modules/auth/views/login.dart';
import 'package:ezbiz/modules/profile/views/user_infor_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'payment_settings_page.dart';

// Trang cá nhân - hiển thị menu cài đặt tài khoản người dùng
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  // Hàm xử lý đăng xuất - xóa dữ liệu lưu trữ và chuyển về trang đăng nhập
  void _handleLogout() async {
    try {
      // Hiển thị loading trong khi chờ xóa dữ liệu
      Get.dialog(
        const Center(child: CircularProgressIndicator(color: Colors.white)),
        barrierDismissible: false,
      );

      // Khởi tạo SharedPreferences và xóa toàn bộ dữ liệu
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      // Giả lập delay ngắn để trải nghiệm mượt mà hơn
      await Future.delayed(const Duration(milliseconds: 500));

      // Chuyển hướng và xóa sạch lịch sử điều hướng
      Get.offAll(() => const LoginPage());
    } catch (e) {
      Get.back(); // Đóng loading nếu lỗi
      Get.snackbar("Lỗi", "Không thể đăng xuất. Vui lòng thử lại.",
          backgroundColor: Colors.redAccent, colorText: Colors.white);
    }
  }

  // Hàm hiển thị hộp thoại xác nhận trước khi đăng xuất
  void _showLogoutConfirmation() {
    Get.defaultDialog(
      title: "Xác nhận thoát",
      middleText: "Bạn có chắc chắn muốn đăng xuất khỏi cửa hàng EzBiz?",
      textConfirm: "Đăng xuất",
      textCancel: "Hủy",
      confirmTextColor: Colors.white,
      buttonColor: Colors.redAccent,
      onConfirm: () {
        Get.back(); // Đóng dialog
        _handleLogout(); // Thực hiện xóa dữ liệu và đăng xuất
      },
    );
  }

  // Màu tím chủ đạo của ứng dụng
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 30),
            _buildHeader(),
            const SizedBox(height: 30),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Cài đặt tài khoản",
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87),
                ),
              ),
            ),
            const SizedBox(height: 10),

            _buildMenuTile(
              icon: Icons.person,
              title: "Thông tin người dùng",
              subtitle: "Thông tin cá nhân cửa hàng",
              onTap: () => Get.to(() => const UserInfoPage()),
            ),
            _buildMenuTile(
              icon: Icons.credit_card,
              title: "Thông tin thanh toán",
              subtitle: "Cấu hình thanh toán của bạn",
              onTap: () => Get.to(() => const PaymentSettingsPage()),
            ),
            _buildMenuTile(
              icon: Icons.verified_user,
              title: "Bảo mật",
              subtitle: "Bảo mật tài khoản của bạn",
              onTap: () {},
            ),

            const SizedBox(height: 40),
            // Sử dụng hàm xác nhận khi nhấn nút
            _buildLogoutButton(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [primaryColor.withOpacity(0.5), primaryColor],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: CircleAvatar(
            radius: 50,
            backgroundColor: Colors.white,
            child: Icon(Icons.storefront, size: 45, color: primaryColor),
          ),
        ),
        const SizedBox(height: 15),
        const Text("Đỗ Na Tra",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const Text("Cửa hàng EzBiz",
            style: TextStyle(color: Colors.grey, fontSize: 14)),
      ],
    );
  }

  Widget _buildMenuTile(
      {required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.1), shape: BoxShape.circle),
          child: Icon(icon, color: primaryColor, size: 24),
        ),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        subtitle: Text(subtitle,
            style: const TextStyle(fontSize: 13, color: Colors.grey)),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  Widget _buildLogoutButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        width: double.infinity,
        height: 55,
        child: OutlinedButton(
          // Gọi hàm xác nhận thay vì thực hiện trực tiếp
          onPressed: _showLogoutConfirmation,
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Colors.redAccent, width: 1.5),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: const Text("ĐĂNG XUẤT",
              style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 16)),
        ),
      ),
    );
  }
}
