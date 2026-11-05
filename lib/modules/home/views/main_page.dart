import 'package:ezbiz/core/widgets/body_main_page.dart';
import 'package:ezbiz/core/services/network_controller.dart';
import 'package:ezbiz/core/views/no_internet_page.dart';
import 'package:ezbiz/core/widgets/fab_bottom_nav_bar.dart';
import 'package:ezbiz/core/widgets/header.dart';
import 'package:ezbiz/modules/analysis/views/analytics_main_page.dart';
import 'package:ezbiz/modules/profile/views/profile_page.dart';
import 'package:ezbiz/modules/tax_ai/views/tax_ai_page.dart';
import 'package:ezbiz/modules/warehouse/views/product.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/checkout/controllers/payment_queue_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/fnb/menu/views/food_items_page.dart';

// Trang chính của ứng dụng - chứa thanh điều hướng và các tab
class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  @override
  void initState() {
    super.initState();
    // Khôi phục các Controller dùng chung nếu bị xóa khi Logout
    if (!Get.isRegistered<NetworkController>()) {
      Get.put(NetworkController(), permanent: true);
    }
    if (!Get.isRegistered<ProductController>()) {
      Get.put(ProductController(), permanent: true);
    }
    if (!Get.isRegistered<OrderHistoryController>()) {
      Get.put(OrderHistoryController(), permanent: true);
    }
    if (!Get.isRegistered<PaymentQueueController>()) {
      Get.put(PaymentQueueController(), permanent: true);
    }
  }

  // Chỉ số tab hiện tại (mặc định là tab đầu tiên)
  int _currentIndex = 0;

  // Thứ tự: Trang chủ (0), Phân tích (1), Chat AI (2), Nhà kho (3), Cá nhân (4)
  final List<String> _title = [
    "",
    "Phân Tích",
    "EZBIZ AI",
    "Nhà Kho",
    "Cá nhân"
  ];

  // Danh sách các màn hình tương ứng với từng tab
  final List<Widget> _screens = [
    BodyMainPage(),
    const AnalyticsMainPage(),
    const ChatAiPage(),
    const ProductBody(),
    const ProfilePage(),
  ];

  // Hàm chuyển tab có kiểm tra mạng (bỏ qua Trang chủ - index 0)
  void _selectTab(int index) {
    FocusScope.of(context).unfocus();
    final networkController = NetworkController.to;
    if (index != 0 && networkController.isOffline.value) {
      final String pageTitle =
          _title[index].isEmpty ? 'Trang chủ' : _title[index];
      Get.to(() => NoInternetPage(
            title: pageTitle,
            onSuccessRetry: () {
              setState(() {
                _currentIndex = index;
              });
            },
          ));
      return;
    }
    setState(() {
      _currentIndex = index;
    });
  }

  // Hàm chuyển tab => AI
  void _goToChatAI() {
    _selectTab(2);
  }

  @override
  Widget build(BuildContext context) {
    // Kiểm tra xem keyboard có đang hiển thị không
    final isKeyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

    return Obx(() {
      final authController = Get.find<AuthController>();
      final user = authController.currentUser.value;
      final isFnb = user?.businessType?.toLowerCase() == 'fnb';

      final String currentTitle = _currentIndex == 3
          ? (isFnb ? "Thực Đơn" : "Nhà Kho")
          : _title[_currentIndex];





      return Scaffold(
        // Dùng Column để đặt Header trên cùng
        body: Column(
          children: [
            // Truyền tiêu đề và logic hiển thị lời chào vào Header
            Header(
              title: currentTitle,
              showGreeting:
                  _currentIndex == 0, // Chỉ hiện lời chào khi ở Tab đầu tiên
              onAvatarTap: () {
                _selectTab(4); // Tab 4 là Profile
              },
            ),

            // Nội dung trang chiếm phần diện tích còn lại
            // Nội dung trang chiếm phần diện tích còn lại (dùng IndexedStack để giữ nguyên trạng thái các tab khi chuyển đổi)
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: [
                  _screens[0],
                  _screens[1],
                  _screens[2],
                  isFnb
                      ? const FoodItemsPage(isEmbedded: true)
                      : _screens[3],
                  _screens[4],
                ],
              ),
            ),
          ],
        ),

        // Nút bấm ở giữa - Chỉ hiện khi không có keyboard
        floatingActionButton: !isKeyboardVisible
            ? Fab(
                onPressed: _goToChatAI,
                isActive: _currentIndex == 2,
              )
            : null, // Ẩn FAB khi keyboard hiển thị

        // Căn lề cho nút FAB lọt vào khe của thanh BottomNav
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

        // Thanh điều hướng (Component CustomBottomNavBar)
        bottomNavigationBar: BottomNavBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            int actualIndex = index;
            if (index >= 2) {
              actualIndex = index + 1; // Dịch index để bỏ qua vị trí FAB
            }
            _selectTab(actualIndex);
          },
        ),
      );
    });
  }
}
