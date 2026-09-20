import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/services/network_controller.dart';
import 'package:ezbiz/core/views/no_internet_page.dart';
import 'package:ezbiz/modules/warehouse/views/all_product.dart';
import 'package:ezbiz/modules/import_export/views/inventory_history_page.dart';
import 'package:ezbiz/modules/taxcalculator/views/tax_estimation_page.dart';
import 'package:ezbiz/modules/checkout/views/checkout_page.dart';
import 'package:ezbiz/modules/history_order/views/order_history_page.dart';
import 'package:ezbiz/modules/inventory_warning/views/inventory_warning_page.dart';
import 'package:ezbiz/modules/category/views/category_list_page.dart';
import 'package:ezbiz/modules/news/view/news_page.dart';
import 'package:ezbiz/modules/supplier/views/supplier_list_page.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/fnb/checkout/views/fnb_checkout_page.dart';
import 'package:ezbiz/modules/fnb/history/views/fnb_order_history_page.dart';
import 'package:ezbiz/modules/fnb/menu/views/food_items_page.dart';
import 'package:ezbiz/modules/fnb/menu/views/fnb_category_list_page.dart';

// Lớp Model định nghĩa dữ liệu cho mỗi mục Menu chức năng
class MenuItemData {
  final String id;
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final List<String> supportedTypes;

  MenuItemData({
    required this.id,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.supportedTypes,
  });
}

// Hàm hỗ trợ điều hướng trang có kiểm tra kết nối mạng
void _navigateToPage(Widget Function() pageBuilder, String title) {
  if (Get.isRegistered<NetworkController>() &&
      Get.find<NetworkController>().isOffline.value) {
    Get.to(() => NoInternetPage(
          title: title.replaceAll('\n', ' '),
          targetPageBuilder: pageBuilder,
        ));
  } else {
    Get.to(pageBuilder);
  }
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
      onTap: () => _navigateToPage(() => const AllProductsPage(), "Kho hàng"),
      supportedTypes: ['grocery'],
    ),
    MenuItemData(
      id: "nhap_xuat_kho",
      title: "Quản lí nhập/\nxuất kho",
      icon: Icons.home_work_outlined,
      color: Colors.red,
      onTap: () => _navigateToPage(
          () => const InventoryHistoryPage(), "Quản lí nhập/xuất kho"),
      supportedTypes: ['grocery'],
    ),
    MenuItemData(
      id: "tinh_thue",
      title: "Tính thuế",
      icon: Icons.calculate_outlined,
      color: Colors.green,
      onTap: () => _navigateToPage(() => const TaxEstimationPage(), "Tính thuế"),
      supportedTypes: ['grocery', 'fnb'],
    ),
    MenuItemData(
      id: "lap_phieu_ban_hang",
      title: "Lập phiếu\nbán hàng",
      icon: Icons.assignment_outlined,
      color: Colors.teal,
      onTap: () =>
          _navigateToPage(() => const CheckoutPage(), "Lập phiếu bán hàng"),
      supportedTypes: ['grocery'],
    ),
    MenuItemData(
      id: "lich_su_ban_hang",
      title: "Lịch sử bán hàng",
      icon: Icons.history_outlined,
      color: Colors.blueAccent,
      onTap: () =>
          _navigateToPage(() => const OrderHistoryPage(), "Lịch sử bán hàng"),
      supportedTypes: ['grocery'],
    ),
    MenuItemData(
      id: "canh_bao_ton_kho",
      title: "Cảnh báo\ntồn kho",
      icon: Icons.error_outline,
      color: Colors.pink,
      onTap: () => _navigateToPage(
          () => const InventoryWarningPage(), "Cảnh báo tồn kho"),
      supportedTypes: ['grocery'],
    ),
    MenuItemData(
      id: "danh_muc_san_pham",
      title: "Danh mục\nsản phẩm",
      icon: Icons.inventory_2_outlined,
      color: Colors.blue,
      onTap: () =>
          _navigateToPage(() => const CategoryListPage(), "Danh mục sản phẩm"),
      supportedTypes: ['grocery'],
    ),
    MenuItemData(
      id: "tin_tuc",
      title: "Tin tức",
      icon: Icons.newspaper,
      color: Colors.orange,
      onTap: () => _navigateToPage(() => const NewsPage(), "Tin tức"),
      supportedTypes: ['grocery', 'fnb'],
    ),
    MenuItemData(
      id: "nha_cung_cap",
      title: "Quản lí nhà\ncung cấp",
      icon: Icons.folder_shared_outlined,
      color: Colors.purple,
      onTap: () => _navigateToPage(
          () => const SupplierListPage(), "Quản lí nhà cung cấp"),
      supportedTypes: ['grocery'],
    ),
    MenuItemData(
      id: "thuc_don_mon_an",
      title: "Thực đơn\n& Món ăn",
      icon: Icons.restaurant_menu,
      color: Colors.deepOrange,
      onTap: () =>
          _navigateToPage(() => const FoodItemsPage(), "Thực đơn & Món ăn"),
      supportedTypes: ['fnb'],
    ),
    MenuItemData(
      id: "lap_phieu_fnb",
      title: "Bán hàng",
      icon: Icons.local_dining,
      color: Colors.teal,
      onTap: () => _navigateToPage(() => const FnbCheckoutPage(), "Bán hàng"),
      supportedTypes: ['fnb'],
    ),
    MenuItemData(
      id: "lich_su_fnb",
      title: "Lịch sử\nbán hàng ",
      icon: Icons.assignment_turned_in_outlined,
      color: Colors.blue,
      onTap: () => _navigateToPage(
          () => const FnbOrderHistoryPage(), "Lịch sử bán hàng"),
      supportedTypes: ['fnb'],
    ),
    MenuItemData(
      id: "danh_muc_fnb",
      title: "Danh mục\nmón ăn",
      icon: Icons.restaurant_outlined,
      color: Colors.blue,
      onTap: () => _navigateToPage(
          () => const FnbCategoryListPage(), "Danh mục món ăn"),
      supportedTypes: ['fnb'],
    ),
  ];

  // Danh sách menu động quan sát được bằng RxList (GetX)
  var menuItems = <MenuItemData>[].obs;

  @override
  void onInit() {
    super.onInit();

    // Đăng ký lắng nghe thay đổi mô hình kinh doanh để tự động tải lại danh sách menu tương ứng
    if (Get.isRegistered<AuthController>()) {
      ever(Get.find<AuthController>().currentUser, (_) {
        loadSavedOrder();
      });
    }

    loadSavedOrder();
  }

  // Tải thứ tự menu đã lưu từ SharedPreferences
  Future<void> loadSavedOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Xác định mô hình kinh doanh hiện tại của user (mặc định là 'grocery')
      String currentType = 'grocery';
      if (Get.isRegistered<AuthController>()) {
        final user = Get.find<AuthController>().currentUser.value;
        if (user != null && user.businessType != null) {
          currentType =
              user.businessType!.toLowerCase() == 'fnb' ? 'fnb' : 'grocery';
        }
      }

      // Lọc danh sách menu gốc phù hợp với mô hình hiện tại
      final List<MenuItemData> filteredOriginalItems = allItems
          .where((item) => item.supportedTypes.contains(currentType))
          .toList();

      // Dùng key lưu trữ SharedPreferences riêng biệt cho từng mô hình
      final String storageKey = 'home_menu_order_$currentType';
      final savedOrder = prefs.getStringList(storageKey);

      if (savedOrder != null && savedOrder.isNotEmpty) {
        List<MenuItemData> orderedList = [];
        for (var id in savedOrder) {
          final item = filteredOriginalItems
              .firstWhereOrNull((element) => element.id == id);
          if (item != null) {
            orderedList.add(item);
          }
        }
        // Đề phòng trường hợp thêm mới phần tử menu trong code
        for (var item in filteredOriginalItems) {
          if (!orderedList.any((element) => element.id == item.id)) {
            orderedList.add(item);
          }
        }
        menuItems.assignAll(orderedList);
      } else {
        // Chưa có dữ liệu lưu thì lấy thứ tự mặc định cho mô hình hiện tại
        menuItems.assignAll(filteredOriginalItems);
      }
    } catch (e) {
      print("Lỗi loadSavedOrder: $e");
      menuItems.assignAll(allItems
          .where((item) => item.supportedTypes.contains('grocery'))
          .toList());
    }
  }

  // Thay đổi vị trí của các phần tử và lưu trực tiếp từ homepage
  Future<void> updateOrderDirectly(int oldIndex, int newIndex) async {
    if (oldIndex < 0 ||
        oldIndex >= menuItems.length ||
        newIndex < 0 ||
        newIndex >= menuItems.length) {
      return;
    }

    final MenuItemData item = menuItems.removeAt(oldIndex);
    menuItems.insert(newIndex, item);

    try {
      final prefs = await SharedPreferences.getInstance();

      String currentType = 'grocery';
      if (Get.isRegistered<AuthController>()) {
        final user = Get.find<AuthController>().currentUser.value;
        if (user != null && user.businessType != null) {
          currentType =
              user.businessType!.toLowerCase() == 'fnb' ? 'fnb' : 'grocery';
        }
      }

      final String storageKey = 'home_menu_order_$currentType';
      final orderIds = menuItems.map((item) => item.id).toList();
      await prefs.setStringList(storageKey, orderIds);
    } catch (e) {
      print("Lỗi saveOrder: $e");
    }
  }

  // Khôi phục về thứ tự mặc định ban đầu
  Future<void> resetToDefault() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      String currentType = 'grocery';
      if (Get.isRegistered<AuthController>()) {
        final user = Get.find<AuthController>().currentUser.value;
        if (user != null && user.businessType != null) {
          currentType =
              user.businessType!.toLowerCase() == 'fnb' ? 'fnb' : 'grocery';
        }
      }

      final List<MenuItemData> filteredOriginalItems = allItems
          .where((item) => item.supportedTypes.contains(currentType))
          .toList();

      menuItems.assignAll(filteredOriginalItems);

      final String storageKey = 'home_menu_order_$currentType';
      await prefs.remove(storageKey);
    } catch (e) {
      print("Lỗi resetToDefault: $e");
    }
  }
}
