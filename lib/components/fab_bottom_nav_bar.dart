import 'package:flutter/material.dart';

// --- Component 1: Nút FAB Gradient ---
class Fab extends StatelessWidget {
  final VoidCallback onPressed;
  const Fab({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 65,
      width: 65,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Color(0xFF7DE2D1), Color(0xFFBD9BFF), Color(0xFF67B0F5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: FloatingActionButton(
        onPressed: onPressed,
        backgroundColor: Colors.transparent,
        elevation: 0,
        shape: const CircleBorder(), // Giúp hiệu ứng bấm (ripple) hình tròn
        child: const Icon(
          Icons.auto_awesome_outlined,
          size: 35,
          color: Colors.white,
        ),
      ),
    );
  }
}

// --- Component 2: Thanh Bottom Navigation ---
class BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;

  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: const Color(0xFFE8F1FF),
      shape: const CircularNotchedRectangle(), // Tạo khe lõm cho FAB
      notchMargin: 10.0, // Khoảng cách khe lõm
      elevation: 0,
      child: SizedBox(
        height: 60,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(Icons.home_outlined, 0),
            _buildNavItem(Icons.bar_chart_outlined, 1),
            const SizedBox(width: 40), // Khoảng trống cho nút FAB ở giữa
            _buildNavItem(Icons.add, 2),
            _buildNavItem(Icons.person_outline, 3),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, int index) {
    bool isActive = currentIndex == index;
    return IconButton(
      icon: Icon(
        icon,
        size: 28,
        color: isActive ? const Color(0xFF6741FF) : Colors.grey.shade500,
      ),
      onPressed: () => onTap(index),
    );
  }
}
