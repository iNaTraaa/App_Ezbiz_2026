import 'package:ezbiz/core/widgets/customize_icons_homepage.dart';
// import 'package:ezbiz/modules/analysis/views/analytics_main_page.dart';
// import 'package:ezbiz/modules/category/views/category_list_page.dart';
// import 'package:ezbiz/modules/checkout/views/checkout_page.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
// import 'package:ezbiz/modules/history_order/views/order_history_page.dart';
// import 'package:ezbiz/modules/import_export/views/inventory_history_page.dart';
// import 'package:ezbiz/modules/inventory_warning/views/inventory_warning_page.dart';
// import 'package:ezbiz/modules/news/view/news_page.dart';
// import 'package:ezbiz/modules/supplier/views/supplier_list_page.dart';
// import 'package:ezbiz/modules/taxcalculator/views/tax_estimation_page.dart';
// import 'package:ezbiz/modules/warehouse/views/all_product.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
// import 'package:http/http.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/checkout/controllers/payment_queue_controller.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/fnb/history/controllers/fnb_order_history_controller.dart';

class BodyMainPage extends StatelessWidget {
  BodyMainPage({super.key});

  // Khởi tạo hoặc tìm controller quản lý vị trí menu
  final HomeMenuController menuController = Get.put(HomeMenuController());

  // Lấy hoặc tạo mới controller lịch sử đơn hàng
  OrderHistoryController get orderController {
    if (Get.isRegistered<OrderHistoryController>()) {
      return Get.find<OrderHistoryController>();
    } else {
      return Get.put(OrderHistoryController());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(15.0),
      child: Column(
        children: [
          // Số dư
          _buildBalanceCard(),
          const SizedBox(height: 5),

          // Lưới menu các chức năng hỗ trợ kéo thả sắp xếp động
          Obx(() {
            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              crossAxisSpacing: 15,
              mainAxisSpacing: 15,
              childAspectRatio: 0.85,
              children: List.generate(menuController.menuItems.length, (index) {
                final item = menuController.menuItems[index];
                return _buildDraggableMenuItem(index, item);
              }),
            );
          }),
        ],
      ),
    );
  }

  final currencyFormat = NumberFormat('#,###', 'vi_VN');
  // Widget Số dư - Phong cách "Blue Crystal" (Xanh Trắng Trong Trẻo)
  Widget _buildBalanceCard() {
    return Container(
      width: double.infinity,
      // Stack để tạo các lớp layer trang trí
      child: Stack(
        children: [
          // Lớp nền Gradient Xanh Sáng (Vivid Blue)
          Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF00C6FB), // Xanh da trời sáng
                  Color(0xFF005BEA), // Xanh dương đậm
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(30),
              // Đổ bóng màu xanh tạo hiệu ứng "Glow" nhẹ
              boxShadow: [
                BoxShadow(
                  color:
                      const Color.fromARGB(255, 255, 255, 255).withOpacity(0.3),
                  spreadRadius: 2,
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: Tiêu đề + Icon Ví
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      "Tổng Doanh Thu",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const Spacer(),
                    // Icon 3 chấm menu
                    // IconButton(
                    //   icon: Icon(
                    //     Icons.more_horiz,
                    //     color: const Color.fromARGB(255, 255, 255, 255)
                    //         .withOpacity(0.6),
                    //   ),
                    //   onPressed: () {
                    //     print('Đã nhấn nút 3 chấm');
                    //     Get.to(() => const AnalyticsMainPage());
                    //   },
                    // ),
                  ],
                ),

                const SizedBox(height: 25),

                // Phần xử lý doanh thu
                Obx(() {
                  final authController = Get.find<AuthController>();
                  final user = authController.currentUser.value;
                  final isFnb = user?.businessType?.toLowerCase() == 'fnb';

                  double targetAmount = 0.0;
                  if (isFnb) {
                    final fnbController = Get.isRegistered<FnbOrderHistoryController>()
                        ? Get.find<FnbOrderHistoryController>()
                        : Get.put(FnbOrderHistoryController());
                    targetAmount = fnbController.todaySale;
                  } else {
                    targetAmount = orderController.todaySale;
                  }

                  return TweenAnimationBuilder<double>(
                    duration: const Duration(seconds: 1),
                    tween: Tween<double>(begin: 0, end: targetAmount),
                    builder: (context, value, child) {
                      return Text(
                        "${currencyFormat.format(value.toInt())} đ",
                        style: const TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.0,
                          shadows: [
                            Shadow(
                              offset: Offset(0, 2),
                              blurRadius: 5.0,
                              color: Colors.black12,
                            ),
                          ],
                        ),
                      );
                    },
                  );
                }),

                const SizedBox(height: 10),
                // Dòng text nhỏ phía dưới
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    "Hôm nay",
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),

          // Họa tiết trang trí (Vòng tròn trắng mờ)

          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withOpacity(0.2),
                    Colors.white.withOpacity(0.0),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -30,
            right: 40,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.08),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Widget cho từng ô Menu
  Widget _buildMenuItem(MenuItemData item, {VoidCallback? onTap}) {
    // Giao diện chính của ô Menu
    Widget content = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(item.icon, size: 32, color: item.color),
          const SizedBox(height: 10),
          Text(
            item.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );

    // Hiển thị Badge số lượng đơn chờ thanh toán trên ô Lập phiếu bán hàng
    if (item.id == 'lap_phieu_ban_hang') {
      return GestureDetector(
        onTap: onTap,
        child: Obx(() {
          final count = PaymentQueueController.to.pendingOrders.length;
          if (count == 0) return content;

          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              content,
              Positioned(
                right: -4,
                top: -4,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                  child: Text(
                    "$count",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          );
        }),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: content,
    );
  }

  // Widget bọc hỗ trợ kéo thả (drag and drop) trực tiếp trên trang chủ
  Widget _buildDraggableMenuItem(int index, MenuItemData item) {
    return DragTarget<int>(
      onWillAccept: (data) => data != null && data != index,
      onAccept: (fromIndex) {
        // Thực hiện cập nhật thứ tự mới khi thả icon vào vị trí mới
        menuController.updateOrderDirectly(fromIndex, index);
      },
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        return LongPressDraggable<int>(
          data: index,
          // Giao diện khi đang được nhấc lên kéo đi
          feedback: Material(
            color: Colors.transparent,
            child: Opacity(
              opacity: 0.8,
              child: SizedBox(
                width: 100,
                height: 110,
                child: _buildMenuItem(item, onTap: null),
              ),
            ),
          ),
          // Giao diện để lại ở vị trí cũ (mờ đi để biểu thị đang di chuyển)
          childWhenDragging: Opacity(
            opacity: 0.3,
            child: _buildMenuItem(item, onTap: null),
          ),
          // Giao diện chính của ô Menu
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              // Tạo hiệu ứng phát sáng với tông màu của icon đó khi rê icon khác qua
              boxShadow: isHovered
                  ? [
                      BoxShadow(
                        color: item.color.withOpacity(0.35),
                        blurRadius: 12,
                        spreadRadius: 2,
                      )
                    ]
                  : [],
            ),
            child: _buildMenuItem(
              item,
              onTap: item.onTap,
            ),
          ),
        );
      },
    );
  }
}
