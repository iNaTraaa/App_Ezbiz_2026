import 'dart:math';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class RevenuePage extends StatefulWidget {
  final List<OrderModel> data;
  const RevenuePage({super.key, required this.data});

  @override
  State<RevenuePage> createState() => _RevenuePageState();
}

class _RevenuePageState extends State<RevenuePage> {
  // Lấy hoặc tạo mới controller
  late final OrderHistoryController controller;

  int touchedIndex = -1;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<OrderHistoryController>()) {
      controller = Get.find<OrderHistoryController>();
    } else {
      controller = Get.put(OrderHistoryController());
    }
  }

  final Color barColor = const Color(0xFF2211C2);
  final Color touchedBarColor = Colors.greenAccent;

  @override
  Widget build(BuildContext context) {
    // Sử dụng Obx để tự động cập nhật khi dữ liệu trong controller thay đổi
    return Obx(() {
      final List<OrderModel> currentOrders =
          controller.filteredOrders.isNotEmpty
              ? controller.filteredOrders
              : widget.data;

      final List<OrderModel> completedOrders =
          currentOrders.where((o) => o.status == 'completed').toList();

      // Tính tổng doanh thu dựa trên danh sách đã lọc
      double totalSales =
          completedOrders.fold(0.0, (sum, item) => sum + item.totalAmount);

      // Xử lý dữ liệu gộp theo thứ trong tuần
      Map<int, double> weeklyData = _processWeeklySales(completedOrders);

      // Tính toán MaxY để biểu đồ cân đối
      double maxVal =
          weeklyData.values.isEmpty ? 1000000 : weeklyData.values.reduce(max);
      if (maxVal == 0) maxVal = 1000000;

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Thẻ hiển thị tổng doanh thu
          _buildRevenueHeader(totalSales),
          const SizedBox(height: 20),

          // Thẻ biểu đồ chi tiết
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "Doanh thu theo ${controller.selectedFilter.value}",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF2211C2),
                  ),
                ),
                const SizedBox(height: 30),
                AspectRatio(
                  aspectRatio: 1.4,
                  child: BarChart(
                    _mainBarData(weeklyData, maxVal),
                  ),
                ),
                const SizedBox(height: 12),
                _buildLegend(),
              ],
            ),
          ),
        ],
      );
    });
  }

  // Giao diện
  Widget _buildRevenueHeader(double total) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2211C2), Color(0xFF4A3AFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2211C2).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "TỔNG DOANH THU THỰC TẾ",
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(total),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: const BoxDecoration(
              color: Color(0xFF2211C2), shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        const Text("Doanh thu đơn hàng",
            style: TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }

  // Xử lý
  Map<int, double> _processWeeklySales(List<OrderModel> orders) {
    Map<int, double> data = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0};
    for (var order in orders) {
      int day = order.createdAt.weekday - 1; // 0 (T2) -> 6 (CN)
      data[day] = (data[day] ?? 0) + order.totalAmount;
    }
    return data;
  }

  BarChartData _mainBarData(Map<int, double> weeklyData, double maxVal) {
    return BarChartData(
      maxY: maxVal * 1.3, 
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => const Color(0xFF2211C2),
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            return BarTooltipItem(
              NumberFormat.compact().format(rod.toY),
              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            );
          },
        ),
        touchCallback: (event, response) {
          setState(() {
            if (!event.isInterestedForInteractions ||
                response == null ||
                response.spot == null) {
              touchedIndex = -1;
              return;
            }
            touchedIndex = response.spot!.touchedBarGroupIndex;
          });
        },
      ),
      titlesData: FlTitlesData(
        show: true,
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 40,
            getTitlesWidget: (val, meta) => SideTitleWidget(
              meta: meta,
              child: Text(
                NumberFormat.compact().format(val),
                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            getTitlesWidget: (val, meta) {
              const titles = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
              return SideTitleWidget(
                meta: meta,
                space: 10,
                child: Text(
                  titles[val.toInt()],
                  style: const TextStyle(
                      color: Colors.grey,
                      fontWeight: FontWeight.bold,
                      fontSize: 12),
                ),
              );
            },
          ),
        ),
      ),
      borderData: FlBorderData(show: false),
      gridData: const FlGridData(show: true, drawVerticalLine: false),
      barGroups: List.generate(7, (i) {
        double y = weeklyData[i] ?? 0;
        return BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: y,
              color: i == touchedIndex ? touchedBarColor : barColor,
              width: 18,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(4)),
              backDrawRodData: BackgroundBarChartRodData(
                show: true,
                toY: maxVal * 1.3,
                color: const Color(0xFF2211C2).withOpacity(0.05),
              ),
            ),
          ],
        );
      }),
    );
  }
}
