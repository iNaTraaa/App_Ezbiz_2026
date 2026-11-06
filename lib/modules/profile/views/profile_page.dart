import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/auth/services/auth_service.dart';
import 'package:ezbiz/modules/auth/views/login.dart';
import 'package:ezbiz/modules/profile/views/user_infor_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'payment_settings_page.dart';
import 'change_password_page.dart';
import 'subscription_plan_page.dart';
import 'package:ezbiz/core/widgets/notify_payment_service.dart';
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  // Màu tím chủ đạo của ứng dụng
  final Color primaryColor = const Color(0xFF2211C2);

  // Lấy AuthController đã được khởi tạo ở main.dart
  AuthController get authController => Get.find<AuthController>();

  // Hàm xử lý đăng xuất - xóa dữ liệu lưu trữ và chuyển về trang đăng nhập
  void _handleLogout() async {
    try {
      // Hiển thị loading trong khi chờ xóa dữ liệu
      Get.dialog(
        const Center(child: CircularProgressIndicator(color: Colors.white)),
        barrierDismissible: false,
      );

      // Đăng xuất Firebase Auth
      await AuthService().signOut();

      // Khởi tạo SharedPreferences và xóa toàn bộ dữ liệu
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      // Xóa tất cả controller để reset dữ liệu
      Get.deleteAll(force: true);
      Get.put(AuthController(), permanent: true);

      // Giả lập delay ngắn để trải nghiệm mượt mà hơn
      await Future.delayed(const Duration(milliseconds: 500));

      // Chuyển hướng và xóa sạch lịch sử điều hướng
      Get.offAll(() => const LoginPage());
    } catch (e) {
      Get.back();
      Get.snackbar("Lỗi", "Không thể đăng xuất. Vui lòng thử lại.",
          backgroundColor: Colors.redAccent, colorText: Colors.white);
    }
  }

  // Hàm hiển thị hộp thoại xác nhận trước khi đăng xuất
  void _showLogoutConfirmation() {
    final Color primaryColor = const Color(0xFF2211C2);

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon minh họa
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: Colors.redAccent,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),

              // Tiêu đề
              const Text(
                "Xác nhận thoát",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 12),

              // Nội dung
              Text(
                "Bạn có chắc chắn muốn đăng xuất khỏi cửa hàng EzBiz? Phiên đăng nhập hiện tại sẽ kết thúc.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),

              // Hàng nút bấm
              Row(
                children: [
                  // Nút Hủy
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Get.back(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: Colors.grey[300]!),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        "Hủy",
                        style: TextStyle(
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Nút Đăng xuất
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Get.back();
                        _handleLogout();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        "Đăng xuất",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      transitionCurve: Curves.easeInOutBack, // Hiệu ứng hiện dialog mượt hơn
    );
  }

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
              icon: Icons.workspace_premium_rounded,
              title: "Gói dịch vụ EzBiz",
              subtitle: "Nâng cấp gói tính năng & AI trợ lý",
              onTap: () => Get.to(() => const SubscriptionPlanPage()),
            ),
            _buildBusinessModelToggle(context),
            _buildMenuTile(
              icon: Icons.person,
              title: "Thông tin người dùng",
              subtitle: "Thông tin cá nhân cửa hàng",
              onTap: () async {
                await Get.to(() => const UserInfoPage());
                // Reload thông tin user sau khi chỉnh sửa
                authController.currentUser.value =
                    await AuthService().getProfile();
              },
            ),
            _buildMenuTile(
              icon: Icons.credit_card,
              title: "Thông tin thanh toán",
              subtitle: "Cấu hình thanh toán của bạn",
              onTap: () => Get.to(() => const PaymentSettingsPage()),
            ),
            _buildMenuTile(
              icon: Icons.notifications_active_rounded,
              title: "Cấp quyền đọc thông báo",
              subtitle: "Cho phép ứng dụng nhận dạng giao dịch thanh toán",
              onTap: () async {
                if (await NotificationService.isPermissionGranted()) {
                  Get.snackbar("Thông báo", "Quyền đọc thông báo đã được cấp",
                      backgroundColor: Colors.green, colorText: Colors.white);
                  return;
                }
                NotificationService.checkAndInitNotification(
                    requestIfNotGranted: true);
              },
            ),
            Obx(() {
              final isGoogle = authController.isGoogleLogin.value;
              if (isGoogle) return const SizedBox.shrink();
              return _buildMenuTile(
                icon: Icons.verified_user,
                title: "Đổi mật khẩu",
                subtitle: "Thay đổi mật khẩu tài khoản",
                onTap: () => Get.to(() => const ChangePasswordPage()),
              );
            }),

            const SizedBox(height: 40),
            // Sử dụng hàm xác nhận khi nhấn nút
            _buildLogoutButton(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildBusinessModelToggle(BuildContext context) {
    return Obx(() {
      final user = authController.currentUser.value;
      final currentType = user?.businessType ?? '';
      final isFnb = currentType.toLowerCase() == 'fnb';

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
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isFnb ? Icons.restaurant_menu : Icons.storefront,
              color: primaryColor,
              size: 24,
            ),
          ),
          title: const Text(
            "Mô hình kinh doanh",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          subtitle: Text(
            'Hiện tại: ' + (isFnb ? "FnB (Ẩm thực)" : "Tạp hóa (Bán lẻ)"),
            style: TextStyle(
              fontSize: 13,
              color: isFnb ? Colors.orange[800] : Colors.grey,
              fontWeight: FontWeight.bold,
            ),
          ),
          trailing: ElevatedButton(
            onPressed: () {
              _showSwitchBusinessModelDialog(context, isFnb);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              "Chuyển đổi",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
      );
    });
  }

  void _showSwitchBusinessModelDialog(BuildContext context, bool currentIsFnb) {
    String targetModel = currentIsFnb ? "Tạp hóa" : "FnB";

    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Xác nhận"),
        content: Text(
            "Bạn có muốn chuyển đổi sang mô hình kinh doanh $targetModel không?"),
        actions: [
          TextButton(
            child: const Text("Hủy"),
            onPressed: () => Get.back(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Get.back();
              _handleSwitchBusinessModel(currentIsFnb ? "Grocery" : "FnB");
            },
            child:
                const Text("Chuyển đổi", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _handleSwitchBusinessModel(String targetType) async {
    try {
      Get.dialog(
        const Center(child: CircularProgressIndicator(color: Colors.white)),
        barrierDismissible: false,
      );

      final success = await authController.changeBusinessType(targetType);

      Get.back(); // Đóng loading dialog

      if (success) {
        Get.snackbar(
          "Thành công",
          "Đã chuyển sang mô hình ${targetType == 'FnB' ? 'FnB (Ẩm thực)' : 'Tạp hóa (Bán lẻ)'}",
          backgroundColor: Colors.green,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
        );
      } else {
        Get.snackbar(
          "Thất bại",
          "Không thể chuyển mô hình. Vui lòng thử lại sau.",
          backgroundColor: Colors.redAccent,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
        );
      }
    } catch (e) {
      Get.back();
      Get.snackbar(
        "Lỗi",
        "Có lỗi xảy ra: $e",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
      );
    }
  }

  Widget _buildSubscriptionTag() {
    return Obx(() {
      final planType = authController.currentUser.value?.subscription?.planType;
      if (planType == null || planType.trim().isEmpty) {
        return const SizedBox.shrink();
      }

      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: primaryColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: primaryColor.withOpacity(0.2)),
        ),
        child: Text(
          planType,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: primaryColor,
          ),
        ),
      );
    });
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
        const SizedBox(height: 12),
        _buildSubscriptionTag(),
        Obx(() => Text(
              authController.currentUser.value?.fullName ?? "Người dùng EzBiz",
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            )),
        const SizedBox(height: 4),
        Obx(() => Text(
              authController.currentUser.value?.email ?? "Cửa hàng EzBiz",
              style: const TextStyle(color: Colors.grey, fontSize: 14),
            )),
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
          // Gọi hàm xác nhận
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
