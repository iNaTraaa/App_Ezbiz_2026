import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:ezbiz/modules/analysis/controllers/fnb_analysis_controller.dart';
import 'package:ezbiz/modules/analysis/models/fnb_chart_model.dart';

class FnbRevenueTab extends StatelessWidget {
  final FnbAnalysisController controller = Get.put(FnbAnalysisController());
  FnbRevenueTab({super.key});

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Obx(() {
      if (controller.isLoading.value && controller.charts.value == null) {
        return const Center(
          child: CircularProgressIndicator(color: Color(0xFF2211C2)),
        );
      }

      final points = controller.activeRevenuePoints;
      final filter = controller.selectedFilter.value;

      double totalRevenue = points.fold(0.0, (sum, p) => sum + p.value);

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Thẻ Tổng Doanh Thu
          Container(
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
                  color: const Color(0xFF2211C2).withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "TỔNG DOANH THU ",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  currencyFormat.format(totalRevenue),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Khung Biểu Đồ
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "Doanh thu theo $filter",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF2211C2),
                  ),
                ),
                const SizedBox(height: 30),
                if (points.isEmpty)
                  const SizedBox(
                    height: 220,
                    child: Center(
                      child: Text("Không có dữ liệu biểu đồ cho kỳ này", style: TextStyle(color: Colors.grey)),
                    ),
                  )
                else
                  _buildLineChart(points, filter),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: Color(0xFF2211C2),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text("Doanh thu thực tế",
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildLineChart(List<FnbChartPoint> points, String filter) {
    double maxVal = points.map((p) => p.value).reduce(max);
    if (maxVal == 0) maxVal = 1000000;

    return SizedBox(
      height: 250,
      child: LineChart(
        LineChartData(
          maxY: maxVal * 1.2,
          minY: 0,
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF2211C2),
              getTooltipItems: (touchedSpots) {
                return touchedSpots.map((spot) {
                  int idx = spot.x.toInt();
                  if (idx >= 0 && idx < points.length) {
                    final p = points[idx];
                    return LineTooltipItem(
                      '${p.label}\n${NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(spot.y)}',
                      const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 11),
                    );
                  }
                  return null;
                }).whereType<LineTooltipItem>().toList();
              },
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 45,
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
                reservedSize: 30,
                getTitlesWidget: (val, meta) {
                  int idx = val.toInt();
                  if (idx < 0 || idx >= points.length) {
                    return const SizedBox.shrink();
                  }

                  // Hiển thị nhãn thưa ra để tránh đè chữ
                  bool shouldShow = false;
                  if (points.length <= 8) {
                    shouldShow = true;
                  } else if (points.length <= 15) {
                    shouldShow = idx % 2 == 0;
                  } else {
                    shouldShow = idx % 5 == 0 || idx == points.length - 1;
                  }

                  if (!shouldShow) return const SizedBox.shrink();

                  return SideTitleWidget(
                    meta: meta,
                    space: 6,
                    child: Text(
                      points[idx].label,
                      style: const TextStyle(color: Colors.grey, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.grey.withValues(alpha: 0.1),
              strokeWidth: 1,
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: List.generate(points.length, (i) {
                return FlSpot(i.toDouble(), points[i].value);
              }),
              isCurved: points.length > 3,
              preventCurveOverShooting: true,
              color: const Color(0xFF2211C2),
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(show: points.length <= 15),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF2211C2).withValues(alpha: 0.35),
                    const Color(0xFF2211C2).withValues(alpha: 0.01),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
