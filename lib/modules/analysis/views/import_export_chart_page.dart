import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/analysis/controllers/analytics_main_controller.dart';

class ImportExportChartPage extends StatefulWidget {
  final List<InventoryTransaction> data;
  const ImportExportChartPage({super.key, required this.data});

  @override
  State<ImportExportChartPage> createState() => _ImportExportChartPageState();
}

class _ImportExportChartPageState extends State<ImportExportChartPage> {
  final double barWidth = 7;
  final Color importColor = Colors.orangeAccent;
  final Color exportColor = const Color(0xFF2211C2);

  final AnalyticsMainController analyticsController = Get.find<AnalyticsMainController>();

  final _compactFormat = NumberFormat.compact(locale: 'vi_VN');
  final _fullCurrencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  @override
  Widget build(BuildContext context) {
    // Đọc trạng thái bộ lọc một cách an toàn
    String filterValue = analyticsController.selectedFilter.value.toLowerCase().trim();
    bool isYearly = filterValue.contains('năm');
    bool is30Days = filterValue.contains('30') || filterValue.contains('tháng');

    double totalIn = widget.data
        .where((t) => t.type == 'import')
        .fold(0.0, (s, i) => s + i.totalValue);
    double totalOut = widget.data
        .where((t) => t.type == 'export')
        .fold(0.0, (s, i) => s + i.totalValue);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummaryRow(totalIn, totalOut),
        const SizedBox(height: 20),
        // Chuyển đổi linh hoạt giữa 3 biểu đồ
        isYearly 
            ? _buildYearlyChartCard(widget.data)
            : (is30Days
                ? _build30DaysChartCard(widget.data)
                : _buildWeeklyChartCard(widget.data)),
      ],
    );
  }

  Widget _buildSummaryRow(double tin, double tout) {
    return Row(
      children: [
        _statBox("Tổng Nhập", tin, importColor),
        const SizedBox(width: 12),
        _statBox("Tổng Xuất", tout, exportColor),
      ],
    );
  }

  Widget _statBox(String title, double val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)
            ]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: Colors.grey, fontSize: 11)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _fullCurrencyFormat.format(val),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  BarTouchData _buildBarTouchData(Map<int, String> labels) {
    return BarTouchData(
      enabled: true,
      touchTooltipData: BarTouchTooltipData(
        getTooltipColor: (_) => Colors.blueGrey,
        tooltipPadding: const EdgeInsets.all(8),
        fitInsideVertically: true,
        fitInsideHorizontally: true,
        getTooltipItem: (group, groupIndex, rod, rodIndex) {
          String label = labels[group.x] ?? '';
          String type = rodIndex == 0 ? 'Nhập' : 'Xuất';
          return BarTooltipItem(
            '$label\n$type: ${NumberFormat.compact(locale: 'vi_VN').format(rod.toY)}đ',
            const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
          );
        },
      ),
    );
  }

  Widget _build30DaysChartCard(List<InventoryTransaction> data) {
    DateTime now = DateTime.now();
    Map<int, List<double>> dailyData = {};
    Map<int, String> dayLabels = {};

    for (int i = 29; i >= 0; i--) {
      DateTime date = now.subtract(Duration(days: i));
      int dayIndex = 29 - i;
      dailyData[dayIndex] = [0.0, 0.0];
      dayLabels[dayIndex] = DateFormat('dd/MM').format(date);
    }

    for (var trans in data) {
      int daysAgo = now.difference(DateTime(trans.timestamp.year, trans.timestamp.month, trans.timestamp.day)).inDays;
      if (daysAgo >= 0 && daysAgo < 30) {
        int dayIndex = 29 - daysAgo;
        if (trans.type == 'import') {
          dailyData[dayIndex]![0] += trans.totalValue;
        } else {
          dailyData[dayIndex]![1] += trans.totalValue;
        }
      }
    }

    double maxVal = _calculateMax(dailyData);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          _buildChartHeader("Biến động Nhập - Xuất (30 ngày)"),
          const SizedBox(height: 35),
          SizedBox(
            height: 250,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 30 * 35.0, 
                child: BarChart(
                  BarChartData(
                    maxY: maxVal,
                    barTouchData: _buildBarTouchData(dayLabels),
                    titlesData: _buildTitles(dayLabels, is30: true),
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(show: true, drawVerticalLine: false),
                    barGroups: List.generate(
                        30, (i) => _buildBarGroup(i, dailyData[i]![0], dailyData[i]![1], width: 6)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildLegend(),
        ],
      ),
    );
  }

  Widget _buildWeeklyChartCard(List<InventoryTransaction> data) {
    final weeklyData = _processWeeklyData(data);
    double maxVal = _calculateMax(weeklyData);
    final weeklyLabels = {0: 'T2', 1: 'T3', 2: 'T4', 3: 'T5', 4: 'T6', 5: 'T7', 6: 'CN'};

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          _buildChartHeader("Biến động Nhập - Xuất (Tuần)"),
          const SizedBox(height: 35),
          AspectRatio(
            aspectRatio: 1.2,
            child: BarChart(
              BarChartData(
                maxY: maxVal,
                barTouchData: _buildBarTouchData(weeklyLabels),
                titlesData: _buildTitles(weeklyLabels, is30: false),
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                barGroups: List.generate(
                    7, (i) => _buildBarGroup(i, weeklyData[i]![0], weeklyData[i]![1], width: 10)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildLegend(),
        ],
      ),
    );
  }

  Widget _buildYearlyChartCard(List<InventoryTransaction> data) {
    DateTime now = DateTime.now();
    int currentYear = now.year;
    
    Map<int, List<double>> yearlyData = {};
    for (int i = 0; i < 12; i++) yearlyData[i] = [0.0, 0.0];

    for (var trans in data) {
      if (trans.timestamp.year == currentYear) {
        int monthIndex = trans.timestamp.month - 1;
        if (trans.type == 'import') {
          yearlyData[monthIndex]![0] += trans.totalValue;
        } else {
          yearlyData[monthIndex]![1] += trans.totalValue;
        }
      }
    }

    double maxVal = _calculateMax(yearlyData);
    final yearlyLabels = {
      0: 'T1', 1: 'T2', 2: 'T3', 3: 'T4', 4: 'T5', 5: 'T6',
      6: 'T7', 7: 'T8', 8: 'T9', 9: 'T10', 10: 'T11', 11: 'T12'
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          _buildChartHeader("Biến động Nhập - Xuất (Năm nay)"),
          const SizedBox(height: 35),
          AspectRatio(
            aspectRatio: 1.2,
            child: BarChart(
              BarChartData(
                maxY: maxVal,
                barTouchData: _buildBarTouchData(yearlyLabels),
                titlesData: _buildTitles(yearlyLabels, is30: false, isYearly: true),
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                barGroups: List.generate(
                    12, (i) => _buildBarGroup(i, yearlyData[i]![0], yearlyData[i]![1], width: 7)), 
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildLegend(),
        ],
      ),
    );
  }

  FlTitlesData _buildTitles(Map<int, String> labels, {required bool is30, bool isYearly = false}) {
    return FlTitlesData(
      show: true,
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 35,
          getTitlesWidget: (val, meta) {
            int index = val.toInt();
            if (is30 && index % 5 != 0 && index != 29) return const SizedBox.shrink();
            return SideTitleWidget(
              meta: meta,
              space: 8,
              child: Text(labels[index] ?? '',
                  style: TextStyle(
                      color: Colors.grey,
                      fontSize: isYearly ? 9 : 10,
                      fontWeight: FontWeight.bold)),
            );
          },
        ),
      ),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 45, 
          getTitlesWidget: (val, meta) => SideTitleWidget(
            meta: meta,
            child: Text(_compactFormat.format(val), style: const TextStyle(fontSize: 9, color: Colors.grey)),
          ),
        ),
      ),
    );
  }

  BarChartGroupData _buildBarGroup(int x, double y1, double y2, {double width = 7}) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(toY: y1, color: importColor, width: width, borderRadius: BorderRadius.circular(2)),
        BarChartRodData(toY: y2, color: exportColor, width: width, borderRadius: BorderRadius.circular(2)),
      ],
    );
  }

  Widget _buildChartHeader(String title) {
    return Row(
      children: [
        const Icon(Icons.bar_chart, color: Colors.grey, size: 20),
        const SizedBox(width: 10),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
      ],
    );
  }

  Map<int, List<double>> _processWeeklyData(List<InventoryTransaction> list) {
    Map<int, List<double>> data = {};
    for (int i = 0; i < 7; i++) data[i] = [0.0, 0.0];
    for (var trans in list) {
      DateTime now = DateTime.now();
      if (now.difference(trans.timestamp).inDays < 7) {
        int index = trans.timestamp.weekday - 1;
        if (trans.type == 'import') data[index]![0] += trans.totalValue;
        else data[index]![1] += trans.totalValue;
      }
    }
    return data;
  }

  double _calculateMax(Map<int, List<double>> data) {
    double maxVal = 0;
    data.values.forEach((v) {
      if (v[0] > maxVal) maxVal = v[0];
      if (v[1] > maxVal) maxVal = v[1];
    });
    return maxVal == 0 ? 1000 : maxVal * 1.3;
  }

  Widget _buildLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _legendItem("Nhập kho", importColor),
        const SizedBox(width: 20),
        _legendItem("Xuất kho", exportColor),
      ],
    );
  }

  Widget _legendItem(String text, Color color) {
    return Row(children: [
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(fontSize: 12, color: Colors.grey)),
    ]);
  }
}