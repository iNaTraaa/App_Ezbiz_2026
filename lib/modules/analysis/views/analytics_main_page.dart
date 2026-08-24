import 'package:ezbiz/modules/analysis/views/product_ranking_page.dart';
import 'package:ezbiz/modules/analysis/views/import_export_chart_page.dart';
import 'package:ezbiz/modules/analysis/views/revenue_page.dart';
import 'package:ezbiz/modules/analysis/views/overview_analytics_page.dart';
import 'package:ezbiz/modules/analysis/controllers/analytics_main_controller.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/analysis/controllers/fnb_analysis_controller.dart';
import 'package:ezbiz/modules/fnb/analysis/views/fnb_overview_tab.dart';
import 'package:ezbiz/modules/fnb/analysis/views/fnb_revenue_tab.dart';
import 'package:ezbiz/modules/fnb/analysis/views/fnb_ranking_tab.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AnalyticsMainPage extends StatefulWidget {
  const AnalyticsMainPage({super.key});

  @override
  State<AnalyticsMainPage> createState() => _AnalyticsMainPageState();
}

class _AnalyticsMainPageState extends State<AnalyticsMainPage> {
  late final AnalyticsMainController analyticsController;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<AnalyticsMainController>()) {
      analyticsController = Get.find<AnalyticsMainController>();
    } else {
      analyticsController = Get.put(AnalyticsMainController());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final authController = Get.find<AuthController>();
      final user = authController.currentUser.value;
      final isFnb = user?.businessType?.toLowerCase() == 'fnb';

      if (isFnb) {
        return DefaultTabController(
          length: 3,
          child: Column(
            children: [
              // Thanh Tab điều hướng FnB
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
                    Tab(text: "Doanh thu", icon: Icon(Icons.bar_chart, size: 20)),
                    Tab(text: "Món ăn", icon: Icon(Icons.star_outline, size: 20)),
                  ],
                ),
              ),

              // Bộ lọc thời gian FnB
              _buildQuickFilter(isFnb),

              // Nội dung hiển thị dữ liệu FnB
              Expanded(
                child: TabBarView(
                  children: [
                    FnbOverviewTab(),
                    FnbRevenueTab(),
                    FnbRankingTab(),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      return DefaultTabController(
        length: 4,
        child: Column(
          children: [
            // Thanh Tab điều hướng Tạp hóa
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

            // Bộ lọc thời gian dùng chung Tạp hóa
            _buildQuickFilter(isFnb),

            // Nội dung hiển thị dữ liệu Tạp hóa
            Expanded(
              child: TabBarView(
                children: [
                  // Tổng quan
                  Obx(() {
                    return OverviewAnalyticsPage(
                      orders: analyticsController.revenueOrders.toList(),
                      filter: analyticsController.selectedFilter.value,
                      isLoading: analyticsController.isLoading.value,
                    );
                  }),

                  // Nhập Xuất
                  Obx(() {
                    if (analyticsController.isLoading.value &&
                        analyticsController.inventoryTransactions.isEmpty) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF2211C2),
                        ),
                      );
                    }
                    return ImportExportChartPage(
                      data: analyticsController.inventoryTransactions.toList(),
                    );
                  }),

                  // Doanh thu
                  Obx(() {
                    if (analyticsController.isLoading.value &&
                        analyticsController.revenueOrders.isEmpty) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF2211C2),
                        ),
                      );
                    }
                    return RevenuePage(
                      data: analyticsController.revenueOrders.toList(),
                    );
                  }),

                  // Sản phẩm
                  Obx(() {
                    if (analyticsController.isLoading.value &&
                        analyticsController.rankedOrders.isEmpty) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF2211C2),
                        ),
                      );
                    }
                    return ProductRankingPage(
                      data: analyticsController.rankedOrders.toList(),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildQuickFilter(bool isFnb) {
    return Obx(() {
      final currentFilter = isFnb
          ? Get.put(FnbAnalysisController()).selectedFilter.value
          : analyticsController.selectedFilter.value;

      return Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        color: Colors.white,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: ["Hôm nay", "7 ngày", "30 ngày", "Năm nay"].map((f) {
            bool isSelected = currentFilter == f;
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
                    if (isFnb) {
                      Get.put(FnbAnalysisController()).selectedFilter.value = f;
                    } else {
                      analyticsController.changeFilter(f);
                    }
                  }
                },
              ),
            );
          }).toList(),
        ),
      );
    });
  }
}
