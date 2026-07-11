import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/warehouse/views/all_product.dart';
import 'package:ezbiz/modules/import_export/views/inventory_history_page.dart';
import 'package:ezbiz/modules/taxcalculator/views/tax_estimation_page.dart';
import 'package:ezbiz/modules/checkout/views/checkout_page.dart';
import 'package:ezbiz/modules/history_order/views/order_history_page.dart';
import 'package:ezbiz/modules/inventory_warning/views/inventory_warning_page.dart';
import 'package:ezbiz/modules/category/views/category_list_page.dart';
import 'package:ezbiz/modules/news/view/news_page.dart';
import 'package:ezbiz/modules/supplier/views/supplier_list_page.dart';

// Lớp Model định nghĩa dữ liệu cho mỗi mục Menu chức năng
class MenuItemData {
  final String id;
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  MenuItemData({
    required this.id,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

// Controller quản lý danh sách và thứ tự menu hiển thị sử dụng GetX
class HomeMenuController extends GetxController {
  // Danh sách các menu mặc định ban đầu
  final List<MenuItemData> allItems = [
    MenuItemData(
      id: "kho_hang",
      title: "Kho hàng",
      icon: Icons.warehouse_outlined,
      color: Colors.pink,
      onTap: () => Get.to(() => const AllProductsPage()),
    ),
    MenuItemData(
      id: "nhap_xuat_kho",
      title: "Quản lí nhập/\nxuất kho",
      icon: Icons.home_work_outlined,
      color: Colors.red,
      onTap: () => Get.to(() => const InventoryHistoryPage()),
    ),
    MenuItemData(
      id: "tinh_thue",
      title: "Tính thuế",
      icon: Icons.calculate_outlined,
      color: Colors.green,
      onTap: () => Get.to(() => const TaxEstimationPage()),
    ),
    MenuItemData(
      id: "lap_phieu_ban_hang",
      title: "Lập phiếu\nbán hàng",
      icon: Icons.assignment_outlined,
      color: Colors.teal,
      onTap: () => Get.to(() => const CheckoutPage()),
    ),
    MenuItemData(
      id: "lich_su_ban_hang",
      title: "Lịch sử bán hàng",
      icon: Icons.history_outlined,
      color: Colors.blueAccent,
      onTap: () => Get.to(() => const OrderHistoryPage()),
    ),
    MenuItemData(
      id: "canh_bao_ton_kho",
      title: "Cảnh báo\ntồn kho",
      icon: Icons.error_outline,
      color: Colors.pink,
      onTap: () => Get.to(() => const InventoryWarningPage()),
    ),
    MenuItemData(
      id: "danh_muc_san_pham",
      title: "Danh mục\nsản phẩm",
      icon: Icons.inventory_2_outlined,
      color: Colors.blue,
      onTap: () => Get.to(() => const CategoryListPage()),
    ),
    MenuItemData(
      id: "tin_tuc",
      title: "Tin tức",
      icon: Icons.newspaper,
      color: Colors.orange,
      onTap: () => Get.to(() => const NewsPage()),
    ),
    MenuItemData(
      id: "nha_cung_cap",
      title: "Quản lí nhà\ncung cấp",
      icon: Icons.folder_shared_outlined,
      color: Colors.purple,
      onTap: () => Get.to(() => const SupplierListPage()),
    ),
  ];

  // Danh sách menu động quan sát được bằng RxList (GetX)
  var menuItems = <MenuItemData>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadSavedOrder();
  }

  // Tải thứ tự menu đã lưu từ SharedPreferences
  Future<void> loadSavedOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedOrder = prefs.getStringList('home_menu_order');
      if (savedOrder != null && savedOrder.isNotEmpty) {
        List<MenuItemData> orderedList = [];
        for (var id in savedOrder) {
          final item = allItems.firstWhereOrNull((element) => element.id == id);
          if (item != null) {
            orderedList.add(item);
          }
        }
        // Đề phòng trường hợp thêm mới phần tử menu trong code
        for (var item in allItems) {
          if (!orderedList.any((element) => element.id == item.id)) {
            orderedList.add(item);
          }
        }
        menuItems.assignAll(orderedList);
      } else {
        // Chưa có dữ liệu lưu thì lấy thứ tự mặc định
        menuItems.assignAll(allItems);
      }
    } catch (e) {
      print("Lỗi loadSavedOrder: $e");
      menuItems.assignAll(allItems);
    }
  }

  // Thay đổi vị trí của các phần tử và lưu trực tiếp từ homepage
  Future<void> updateOrderDirectly(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= menuItems.length || newIndex < 0 || newIndex >= menuItems.length) {
      return;
    }
    
    final MenuItemData item = menuItems.removeAt(oldIndex);
    menuItems.insert(newIndex, item);

    try {
      final prefs = await SharedPreferences.getInstance();
      final orderIds = menuItems.map((item) => item.id).toList();
      await prefs.setStringList('home_menu_order', orderIds);
    } catch (e) {
      print("Lỗi saveOrder: $e");
    }
  }

  // Khôi phục về thứ tự mặc định ban đầu
  Future<void> resetToDefault() async {
    menuItems.assignAll(allItems);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('home_menu_order');
    } catch (e) {
      print("Lỗi resetToDefault: $e");
    }
  }
}
