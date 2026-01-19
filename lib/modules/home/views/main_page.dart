import 'package:ezbiz/core/widgets/body_main_page.dart';
import 'package:ezbiz/core/widgets/fab_bottom_nav_bar.dart';
import 'package:ezbiz/core/widgets/header.dart';
import 'package:ezbiz/modules/analysis/views/analytics_main_page.dart';
import 'package:ezbiz/modules/profile/views/profile_page.dart';
import 'package:ezbiz/modules/warehouse/views/product.dart';
import 'package:flutter/material.dart';

// Trang chính của ứng dụng - chứa thanh điều hướng và các tab
class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  // Chỉ số tab hiện tại (mặc định là tab đầu tiên)
  int _currentIndex = 0;

  // Tiêu đề của từng tab - index 0 để trống vì đã có phần "Chào bạn..."
  final List<String> _title = ["", "Phân Tích", "Nhà Kho", "Cá nhân"];

  // Danh sách các màn hình tương ứng với từng tab
  final List<Widget> _screens = [
    BodyMainPage(),
    const AnalyticsMainPage(),
    const ProductBody(),
    const ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Dùng Column để đặt Header trên cùng
      body: Column(
        children: [
          // Truyền tiêu đề và logic hiển thị lời chào vào Header
          Header(
            title: _title[_currentIndex],
            showGreeting:
                _currentIndex == 0, // Chỉ hiện lời chào khi ở Tab đầu tiên
          ),

          // Nội dung trang chiếm phần diện tích còn lại
          Expanded(child: _screens[_currentIndex]),
        ],
      ),

      // Nút bấm ở giữa (Component CustomFab)
      floatingActionButton: Fab(
        onPressed: () {
          print("Nút AI được nhấn!");
        },
      ),

      // Căn lề cho nút FAB lọt vào khe của thanh BottomNav
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      // Thanh điều hướng (Component CustomBottomNavBar)
      bottomNavigationBar: BottomNavBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
    );
  }
}
