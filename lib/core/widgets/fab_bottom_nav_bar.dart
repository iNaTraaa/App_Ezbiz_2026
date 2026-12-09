import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';

class Fab extends StatelessWidget {
  final VoidCallback onPressed;
  final bool isActive; // Thêm trạng thái active
  const Fab({super.key, required this.onPressed, this.isActive = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 65,
      width: 65,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: isActive
              ? [
                  const Color(0xFF5BC0B0),
                  const Color(0xFF9D7BDF),
                  const Color(0xFF4790D5)
                ] // Màu đậm hơn khi active
              : [
                  const Color(0xFF7DE2D1),
                  const Color(0xFFBD9BFF),
                  const Color(0xFF67B0F5)
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: const Color(0xFFBD9BFF).withOpacity(0.5),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: FloatingActionButton(
        heroTag: 'main_chat_fab_unique_tag',
        onPressed: onPressed,
        backgroundColor: Colors.transparent,
        elevation: 0,
        shape: const CircleBorder(),
        child: Icon(
          isActive ? Icons.auto_awesome : Icons.auto_awesome_outlined,
          size: 35,
          color: Colors.white,
        ),
      ),
    );
  }
}

//  Thanh Bottom Navigation
// Thứ tự tab thực tế: Trang chủ (0), Phân tích (1), Chat AI (2 - FAB), Nhà kho (3), Cá nhân (4)
// BottomNavBar chỉ hiển thị 4 nút: index 0, 1, 2, 3 (mapping đến tab 0, 1, 3, 4)
class BottomNavBar extends StatelessWidget {
  final int currentIndex; // Index tab thực tế (0-4)
  final Function(int) onTap;

  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final authController = Get.find<AuthController>();
      final user = authController.currentUser.value;
      final isFnb = user?.businessType?.toLowerCase() == 'fnb';
      final IconData warehouseIcon = isFnb ? Icons.restaurant_menu : Icons.inventory_2_outlined;

      return BottomAppBar(
        color: const Color(0xFFE8F1FF),
        shape: const CircularNotchedRectangle(), // Tạo khe lõm cho FAB
        notchMargin: 5.0, // Khoảng cách khe lõm
        elevation: 0,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home_outlined, 0, currentIndex == 0),
              _buildNavItem(Icons.bar_chart_outlined, 1, currentIndex == 1),
              const SizedBox(
                  width: 40), // Khoảng trống cho nút FAB ở giữa (tab Chat AI)
              _buildNavItem(warehouseIcon, 2,
                  currentIndex == 3), // Nhà kho / Thực đơn - tab thực tế là 3
              _buildNavItem(Icons.person_outline, 3,
                  currentIndex == 4), // Cá nhân - tab thực tế là 4
            ],
          ),
        ),
      );
    });
  }

  Widget _buildNavItem(IconData icon, int navIndex, bool isActive) {
    return IconButton(
      icon: Icon(
        icon,
        size: 28,
        color: isActive ? const Color(0xFF6741FF) : Colors.grey.shade500,
      ),
      onPressed: () => onTap(navIndex),
    );
  }
}
