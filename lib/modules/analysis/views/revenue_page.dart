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

      // Xác định loại biểu đồ dựa trên bộ lọc
      String filterValue = controller.selectedFilter.value;
      bool is30Days = filterValue == 'Tháng này';
      bool isThisYear = filterValue == 'Năm nay'; // Thêm cờ nhận diện năm nay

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
                  isThisYear
                      ? "Doanh thu năm nay"
                      : (is30Days
                          ? "Doanh thu 30 ngày qua"
                          : "Doanh thu theo ${controller.selectedFilter.value}"),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF2211C2),
                  ),
                ),
                const SizedBox(height: 30),
                // Lựa chọn biểu đồ hiển thị
                isThisYear
                    ? _buildYearlyChart(completedOrders)
                    : (is30Days
                        ? _build30DaysChart(completedOrders)
                        : _buildWeeklyChart(completedOrders)),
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

  // Biểu đồ trong 30 ngày
  Widget _build30DaysChart(List<OrderModel> orders) {
    DateTime now = DateTime.now();

    // Tạo map dữ liệu cho 30 ngày qua
    Map<int, double> dailyData = {};
    Map<int, String> dayLabels = {};

    for (int i = 29; i >= 0; i--) {
      DateTime date = now.subtract(Duration(days: i));
      int dayIndex = 29 - i;
      dailyData[dayIndex] = 0;
      dayLabels[dayIndex] = DateFormat('dd/MM').format(date);
    }

    // Gộp doanh thu theo ngày
    for (var order in orders) {
      int daysAgo = now
          .difference(DateTime(
            order.createdAt.year,
            order.createdAt.month,
            order.createdAt.day,
          ))
          .inDays;

      if (daysAgo >= 0 && daysAgo < 30) {
        int dayIndex = 29 - daysAgo;
        dailyData[dayIndex] = (dailyData[dayIndex] ?? 0) + order.totalAmount;
      }
    }

    // Tính MaxY
    double maxVal =
        dailyData.values.isEmpty ? 1000000 : dailyData.values.reduce(max);
    if (maxVal == 0) maxVal = 1000000;

    return SizedBox(
      height: 250,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 30 * 28.0, // Mỗi cột 28px
          child: BarChart(
            BarChartData(
              maxY: maxVal * 1.3,
              barTouchData: BarTouchData(
                enabled: true,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => const Color(0xFF2211C2),
                  tooltipPadding: const EdgeInsets.all(8),
                  fitInsideVertically: true,
                  fitInsideHorizontally: true,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    String label = dayLabels[group.x] ?? '';
                    return BarTooltipItem(
                      '$label\n${NumberFormat.compact(locale: 'vi_VN').format(rod.toY)}đ',
                      const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 11),
                    );
                  },
                ),
                touchCallback: (event, response) {
                  setState(() {
                    if (response != null && response.spot != null) {
                      touchedIndex = response.spot!.touchedBarGroupIndex;
                    } else {
                      touchedIndex = -1;
                    }
                  });
                },
              ),
              titlesData: FlTitlesData(
                show: true,
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 50,
                    getTitlesWidget: (val, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        NumberFormat.compact(locale: 'vi_VN').format(val),
                        style: const TextStyle(fontSize: 9, color: Colors.grey),
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 35,
                    getTitlesWidget: (val, meta) {
                      int index = val.toInt();
                      // Hiện label mỗi 5 ngày
                      if (index % 5 == 0 || index == 29) {
                        return SideTitleWidget(
                          meta: meta,
                          space: 6,
                          child: Transform.rotate(
                            angle: -0.5,
                            child: Text(
                              dayLabels[index] ?? '',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontWeight: FontWeight.bold,
                                fontSize: 8,
                              ),
                            ),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              barGroups: List.generate(30, (i) {
                double y = dailyData[i] ?? 0;
                return BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: y,
                      color: i == touchedIndex ? touchedBarColor : barColor,
                      width: 14,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(3)),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxVal * 1.3,
                        color: const Color(0xFF2211C2).withOpacity(0.03),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  // Biểu đồ tuần
  Widget _buildWeeklyChart(List<OrderModel> orders) {
    Map<int, double> weeklyData = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0};
    for (var order in orders) {
      int day = order.createdAt.weekday - 1;
      weeklyData[day] = (weeklyData[day] ?? 0) + order.totalAmount;
    }

    double maxVal =
        weeklyData.values.isEmpty ? 1000000 : weeklyData.values.reduce(max);
    if (maxVal == 0) maxVal = 1000000;

    return AspectRatio(
      aspectRatio: 1.4,
      child: BarChart(
        BarChartData(
          maxY: maxVal * 1.3,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF2211C2),
              fitInsideVertically: true,
              fitInsideHorizontally: true,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                return BarTooltipItem(
                  NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(rod.toY),
                  const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                );
              },
            ),
            touchCallback: (event, response) {
              setState(() {
                if (response != null && response.spot != null) {
                  touchedIndex = response.spot!.touchedBarGroupIndex;
                } else {
                  touchedIndex = -1;
                }
              });
            },
          ),
          titlesData: FlTitlesData(
            show: true,
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (val, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(
                    NumberFormat.compact(locale: 'vi_VN').format(val),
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
        ),
      ),
    );
  }

  // Biểu đồ năm 
  Widget _buildYearlyChart(List<OrderModel> orders) {
    DateTime now = DateTime.now();
    int currentYear = now.year;

    // Khởi tạo map cho 12 tháng (từ 0 đến 11)
    Map<int, double> monthlyData = {
      0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0,
      6: 0, 7: 0, 8: 0, 9: 0, 10: 0, 11: 0
    };

    // Gộp doanh thu theo tháng trong năm hiện tại
    for (var order in orders) {
      if (order.createdAt.year == currentYear) {
        int monthIndex = order.createdAt.month - 1;
        monthlyData[monthIndex] = (monthlyData[monthIndex] ?? 0) + order.totalAmount;
      }
    }

    double maxVal =
        monthlyData.values.isEmpty ? 1000000 : monthlyData.values.reduce(max);
    if (maxVal == 0) maxVal = 1000000;

    return AspectRatio(
      aspectRatio: 1.4,
      child: BarChart(
        BarChartData(
          maxY: maxVal * 1.3,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF2211C2),
              fitInsideVertically: true,
              fitInsideHorizontally: true,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                return BarTooltipItem(
                  NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(rod.toY),
                  const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                );
              },
            ),
            touchCallback: (event, response) {
              setState(() {
                if (response != null && response.spot != null) {
                  touchedIndex = response.spot!.touchedBarGroupIndex;
                } else {
                  touchedIndex = -1;
                }
              });
            },
          ),
          titlesData: FlTitlesData(
            show: true,
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (val, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(
                    NumberFormat.compact(locale: 'vi_VN').format(val),
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (val, meta) {
                  const titles = [
                    'T1', 'T2', 'T3', 'T4', 'T5', 'T6',
                    'T7', 'T8', 'T9', 'T10', 'T11', 'T12'
                  ];
                  return SideTitleWidget(
                    meta: meta,
                    space: 10,
                    child: Text(
                      titles[val.toInt()],
                      style: const TextStyle(
                          color: Colors.grey,
                          fontWeight: FontWeight.bold,
                          fontSize: 10), // Font size nhỏ hơn một chút cho vừa
                    ),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          barGroups: List.generate(12, (i) {
            double y = monthlyData[i] ?? 0;
            return BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: y,
                  color: i == touchedIndex ? touchedBarColor : barColor,
                  width: 12, 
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
        ),
      ),
    );
  }
}