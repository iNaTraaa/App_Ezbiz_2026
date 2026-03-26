import 'package:ezbiz/modules/analysis/views/analytics_main_page.dart';
import 'package:ezbiz/modules/category/views/category_list_page.dart';
import 'package:ezbiz/modules/checkout/views/checkout_page.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:ezbiz/modules/history_order/views/order_history_page.dart';
import 'package:ezbiz/modules/import_export/views/inventory_history_page.dart';
import 'package:ezbiz/modules/inventory_warning/views/inventory_warning_page.dart';
import 'package:ezbiz/modules/news/view/news_page.dart';
import 'package:ezbiz/modules/supplier/views/supplier_list_page.dart';
import 'package:ezbiz/modules/taxcalculator/views/tax_estimation_page.dart';
import 'package:ezbiz/modules/warehouse/views/all_product.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart';
import 'package:intl/intl.dart';

class BodyMainPage extends StatelessWidget {
  BodyMainPage({super.key});

  // Lấy hoặc tạo mới controller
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
          const SizedBox(height: 1),

          // Menu các chức năng
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
            childAspectRatio: 0.85,
            children: [
              _buildMenuItem(
                Icons.warehouse_outlined,
                "Kho hàng",
                Colors.pink,
                onTap: () {
                  Get.to(() => const AllProductsPage());
                },
              ),
              _buildMenuItem(
                Icons.home_work_outlined,
                "Quản lí nhập/\nxuất kho",
                Colors.red,
                onTap: () {
                  Get.to(() => const InventoryHistoryPage());
                },
              ),
              _buildMenuItem(
                Icons.calculate_outlined,
                "Tính thuế",
                Colors.green,
                onTap: () {
                  Get.to(() => const TaxEstimationPage());
                },
              ),
              _buildMenuItem(
                Icons.assignment_outlined,
                "Lập phiếu\nbán hàng",
                Colors.teal,
                onTap: () {
                  Get.to(() => const CheckoutPage());
                },
              ),
              _buildMenuItem(
                Icons.history_outlined,
                "Lịch sử bán hàng",
                Colors.blueAccent,
                onTap: () {
                  Get.to(() => const OrderHistoryPage());
                },
              ),
              _buildMenuItem(
                Icons.error_outline,
                "Cảnh báo\ntồn kho",
                Colors.pink,
                onTap: () {
                  Get.to(() => const InventoryWarningPage());
                },
              ),
              _buildMenuItem(
                Icons.inventory_2_outlined,
                "Danh mục\nsản phẩm",
                Colors.blue,
                onTap: () {
                  Get.to(() => const CategoryListPage());
                },
              ),
              _buildMenuItem(
                Icons.newspaper,
                "Tin tức",
                Colors.orange,
                onTap: () {
                  Get.to(() => const NewsPage());
                },
              ),
              _buildMenuItem(
                Icons.folder_shared_outlined,
                "Quản lí nhà\ncung cấp",
                Colors.purple,
                onTap: () {
                  Get.to(() => const SupplierListPage());
                },
              ),
            ],
          ),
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
                  double targetAmount = orderController.todaySale;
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
  Widget _buildMenuItem(IconData icon, String title, Color color,
      {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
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
            Icon(icon, size: 32, color: color),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
