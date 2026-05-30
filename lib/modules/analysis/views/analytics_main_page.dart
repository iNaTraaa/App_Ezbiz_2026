import 'package:ezbiz/modules/analysis/views/product_ranking_page.dart';
import 'package:ezbiz/modules/analysis/views/import_export_chart_page.dart';
import 'package:ezbiz/modules/analysis/views/revenue_page.dart';
import 'package:ezbiz/modules/analysis/views/overview_analytics_page.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:ezbiz/modules/import_export/controllers/transaction_controller.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AnalyticsMainPage extends StatefulWidget {
  const AnalyticsMainPage({super.key});

  @override
  State<AnalyticsMainPage> createState() => _AnalyticsMainPageState();
}

class _AnalyticsMainPageState extends State<AnalyticsMainPage> {
  String _filter = "Hôm nay";

  // Khởi tạo (Nếu đã có thì lấy (find), nếu chưa có thì nạp (put))
  late final OrderHistoryController orderController;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<OrderHistoryController>()) {
      orderController = Get.find<OrderHistoryController>();
    } else {
      orderController = Get.put(OrderHistoryController());
    }
    // Chạy đồng bộ filter ngay khi khởi tạo
    _syncOrderFilter(_filter);
  }

  // Hàm đồng bộ filter sang OrderHistoryController
  void _syncOrderFilter(String filterName) {
    orderController.selectedFilter.value = filterName;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          // Thanh Tab điều hướng
          Container(
            color: Colors.white,
            child: const TabBar(
              indicatorColor: Color(0xFF2211C2),
              labelColor: Color(0xFF2211C2),
              unselectedLabelColor: Colors.grey,
              indicatorWeight: 3,
              labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              tabs: [
                Tab(text: "Tổng quan", icon: Icon(Icons.insights, size: 20)),
                Tab(
                    text: "Nhập Xuất",
                    icon: Icon(Icons.import_export_rounded, size: 20)),
                Tab(text: "Doanh thu", icon: Icon(Icons.bar_chart, size: 20)),
                Tab(text: "Sản phẩm", icon: Icon(Icons.star_outline, size: 20)),
              ],
            ),
          ),

          // Bộ lọc thời gian dùng chung
          _buildQuickFilter(),

          // Nội dung hiển thị dữ liệu
          Expanded(
            child: TabBarView(
              children: [
                // 1. Tổng quan
                Obx(() => OverviewAnalyticsPage(
                      orders: orderController.orders.toList(),
                      filter: _filter,
                    )),

                // 2. Dùng cho InventoryTransaction (Dữ liệu Kho)
                StreamBuilder<List<InventoryTransaction>>(
                  stream: TransactionController().transactionHistory,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return const Center(child: Text("Lỗi dữ liệu kho"));
                    }

                    final filteredInventory = _applyFilter(snapshot.data ?? []);
                    return ImportExportChartPage(data: filteredInventory);
                  },
                ),

                // 3. Doanh thu (Dữ liệu Đơn hàng)
                Obx(() => RevenuePage(data: orderController.filteredOrders)),

                // 4. Sản phẩm (Dữ liệu Đơn hàng )
                Obx(() =>
                    ProductRankingPage(data: orderController.filteredOrders)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilter() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"].map((f) {
          bool isSelected = _filter == f;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(f,
                  style: TextStyle(
                      fontSize: 12,
                      color: isSelected ? Colors.white : Colors.black87)),
              selected: isSelected,
              selectedColor: const Color(0xFF2211C2),
              backgroundColor: const Color(0xFFF1F4F8),
              onSelected: (val) {
                if (val) {
                  setState(() {
                    _filter = f;
                    _syncOrderFilter(
                        f); // Cập nhật filter cho Controller đơn hàng
                  });
                }
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  // Logic lọc dành riêng cho nhâp xuất kho hàng
  List<InventoryTransaction> _applyFilter(List<InventoryTransaction> list) {
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);

    if (_filter == "Hôm nay") {
      return list
          .where((t) =>
              t.timestamp.isAfter(today) || t.timestamp.isAtSameMomentAs(today))
          .toList();
    } else if (_filter == "7 ngày") {
      return list
          .where((t) => now.difference(t.timestamp).inDays <= 7)
          .toList();
    } else if (_filter == "30 ngày") {
      return list
          .where((t) => now.difference(t.timestamp).inDays <= 30)
          .toList();
    } else if (_filter == "Năm nay") {
      DateTime yearStart = DateTime(now.year, 1, 1);
      return list
          .where((t) =>
              t.timestamp.isAfter(yearStart) ||
              t.timestamp.isAtSameMomentAs(yearStart))
          .toList();
    }

    return list;
  }
}
