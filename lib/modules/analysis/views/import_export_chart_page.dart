import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';

class ImportExportChartPage extends StatefulWidget {
  final List<InventoryTransaction> data;
  const ImportExportChartPage({super.key, required this.data});

  @override
  State<ImportExportChartPage> createState() => _RevenueTabState();
}

class _RevenueTabState extends State<ImportExportChartPage> {
  final double barWidth = 7;
  final Color importColor = Colors.orangeAccent;
  final Color exportColor = const Color(0xFF2211C2);

  @override
  Widget build(BuildContext context) {
    // Tính tổng quát để hiện ở thẻ Summary
    double totalIn = widget.data
        .where((t) => t.type == 'import')
        .fold(0.0, (s, i) => s + i.totalValue);
    double totalOut = widget.data
        .where((t) => t.type == 'export')
        .fold(0.0, (s, i) => s + i.totalValue);

    // Xử lý dữ liệu cho biểu đồ 
    final weeklyData = _processWeeklyData(widget.data);
    double maxVal = _calculateMax(weeklyData);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummaryRow(totalIn, totalOut),
        const SizedBox(height: 20),
        _buildChartCard(weeklyData, maxVal),
      ],
    );
  }

  // Thẻ Summary hiển thị tổng tiền Nhập/Xuất
  Widget _buildSummaryRow(double tin, double tout) {
    final fmt = NumberFormat.compactCurrency(locale: 'vi_VN', symbol: '₫');
    return Row(
      children: [
        _statBox("Tiền Nhập", tin, importColor),
        const SizedBox(width: 12),
        _statBox("Tiền Xuất", tout, exportColor),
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
            Text(title,
                style: const TextStyle(color: Colors.grey, fontSize: 11)),
            Text(
                NumberFormat.compactCurrency(locale: 'vi_VN', symbol: '₫')
                    .format(val),
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  // Thẻ chứa biểu đồ fl_chart
  Widget _buildChartCard(Map<int, List<double>> chartData, double max) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.bar_chart, color: Colors.grey, size: 20),
              SizedBox(width: 10),
              Text("Biến động Nhập - Xuất",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 35),
          AspectRatio(
            aspectRatio: 1.2,
            child: BarChart(
              BarChartData(
                maxY: max,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => Colors.blueGrey,
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: _bottomTitles,
                      reservedSize: 30,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: _leftTitles,
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                barGroups: _buildBarGroups(chartData),
                gridData: const FlGridData(show: true, drawVerticalLine: false),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildLegend(),
        ],
      ),
    );
  }

  // Xử lý dữ liệu
  Map<int, List<double>> _processWeeklyData(List<InventoryTransaction> list) {
    Map<int, List<double>> data = {};
    for (int i = 0; i < 7; i++) data[i] = [0.0, 0.0];

    for (var trans in list) {
      // Chỉ lấy các giao dịch trong tuần này
      DateTime now = DateTime.now();
      if (now.difference(trans.timestamp).inDays < 7) {
        int index = trans.timestamp.weekday - 1; // 0 (T2) -> 6 (CN)
        if (trans.type == 'import') {
          data[index]![0] += trans.totalValue;
        } else {
          data[index]![1] += trans.totalValue;
        }
      }
    }
    return data;
  }

  double _calculateMax(Map<int, List<double>> data) {
    double max = 0;
    data.values.forEach((v) {
      if (v[0] > max) max = v[0];
      if (v[1] > max) max = v[1];
    });
    return max == 0 ? 1000 : max * 1.2;
  }

  List<BarChartGroupData> _buildBarGroups(Map<int, List<double>> data) {
    return List.generate(7, (i) {
      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
              toY: data[i]![0],
              color: importColor,
              width: barWidth,
              borderRadius: BorderRadius.circular(2)),
          BarChartRodData(
              toY: data[i]![1],
              color: exportColor,
              width: barWidth,
              borderRadius: BorderRadius.circular(2)),
        ],
      );
    });
  }

  // Định dạng các trục tọa độ
  Widget _leftTitles(double value, TitleMeta meta) {
    return SideTitleWidget(
      meta: meta,
      child: Text(NumberFormat.compact().format(value),
          style: const TextStyle(fontSize: 10, color: Colors.grey)),
    );
  }

  Widget _bottomTitles(double value, TitleMeta meta) {
    const titles = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    return SideTitleWidget(
      meta: meta,
      child: Text(titles[value.toInt()],
          style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
    );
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
      Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(fontSize: 12, color: Colors.grey)),
    ]);
  }
}
