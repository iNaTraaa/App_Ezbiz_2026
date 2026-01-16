import 'package:ezbiz/modules/category/views/category_list_page.dart';
import 'package:ezbiz/modules/checkout/views/checkout_page.dart';
import 'package:ezbiz/modules/import_export/views/inventory_history_page.dart';
import 'package:ezbiz/modules/supplier/views/supplier_list_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class BodyMainPage extends StatelessWidget {
  const BodyMainPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          // Số dư
          _buildBalanceCard(),
          const SizedBox(height: 20),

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
                Icons.inventory_2_outlined,
                "Danh mục\nsản phẩm",
                Colors.blue,
                onTap: () {
                  Get.to(() => const CategoryListPage());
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
                Icons.folder_shared_outlined,
                "Quản lí nhà\ncung cấp",
                Colors.purple,
                onTap: () {
                  Get.to(() => const SupplierListPage());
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
                Icons.bar_chart_outlined,
                "Doanh Thu",
                Colors.blueAccent,
              ),
              _buildMenuItem(
                Icons.error_outline,
                "Cảnh báo\ntồn kho",
                Colors.pink,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Widget Số dư
  Widget _buildBalanceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F9),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            spreadRadius: 2,
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Doanh thu hôm nay",
            style: TextStyle(
              color: Colors.grey,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            "1.000.000 vnđ",
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: Colors.black.withOpacity(0.85),
              letterSpacing: -0.5,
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
