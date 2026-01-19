import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ProductRankingPage extends StatelessWidget {
  final List<OrderModel> data;
  const ProductRankingPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    // Xử lý dữ liệu: Gom nhóm số lượng bán theo tên sản phẩm từ các đơn hàng
    Map<String, int> productStats = {};

    for (var order in data) {
      if (order.status == 'completed') {
        for (var item in order.items) {
          String name = item.productName ?? "Sản phẩm ẩn";
          productStats[name] = (productStats[name] ?? 0) + item.quantity;
        }
      }
    }

    // Sắp xếp lấy 5 sản phẩm bán chạy nhất
    var sortedEntries = productStats.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    var topProducts = sortedEntries.take(5).toList();

    // Tính giá trị maxY để biểu đồ cân đối
    double maxQty = topProducts.isEmpty
        ? 10
        : topProducts
            .map((e) => e.value)
            .reduce((a, b) => a > b ? a : b)
            .toDouble();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F4F8),
      body: topProducts.isEmpty
          ? const Center(child: Text("Chưa có dữ liệu bán hàng"))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  "Top 5 sản phẩm bán chạy",
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2211C2)),
                ),
                const SizedBox(height: 20),

                // Hiển thị biểu đồ theo mẫu bạn cung cấp
                Container(
                  height: 300,
                  padding: const EdgeInsets.only(top: 20, right: 10, left: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: _BarChart(topProducts: topProducts, maxY: maxQty + 2),
                ),

                const SizedBox(height: 25),

                // Danh sách chi tiết bên dưới
                const Text(
                  "Chi tiết số lượng",
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ...topProducts.map((e) => _buildDetailItem(e.key, e.value)),
              ],
            ),
    );
  }

  Widget _buildDetailItem(String name, int qty) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFF1F4F8),
          child: Icon(Icons.inventory_2, size: 18, color: Color(0xFF2211C2)),
        ),
        title: Text(name,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        trailing: Text("$qty sản phẩm",
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Colors.blue)),
      ),
    );
  }
}

// code fl_chart
class _BarChart extends StatelessWidget {
  final List<MapEntry<String, int>> topProducts;
  final double maxY;

  const _BarChart({required this.topProducts, required this.maxY});

  @override
  Widget build(BuildContext context) {
    return BarChart(
      BarChartData(
        barTouchData: barTouchData,
        titlesData: titlesData,
        borderData: borderData,
        barGroups: barGroups,
        gridData: const FlGridData(show: false),
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
      ),
    );
  }

  BarTouchData get barTouchData => BarTouchData(
        enabled: false,
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (group) => Colors.transparent,
          tooltipPadding: EdgeInsets.zero,
          tooltipMargin: 8,
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            return BarTooltipItem(
              rod.toY.round().toString(),
              const TextStyle(
                color: Color(0xFF2211C2),
                fontWeight: FontWeight.bold,
              ),
            );
          },
        ),
      );

  Widget getTitles(double value, TitleMeta meta) {
    const style = TextStyle(
      color: Colors.grey,
      fontWeight: FontWeight.bold,
      fontSize: 11,
    );

    // Lấy tên sản phẩm rút gọn để hiển thị ở trục dưới
    String text = "";
    int index = value.toInt();
    if (index >= 0 && index < topProducts.length) {
      String fullName = topProducts[index].key;
      text = fullName.length > 8 ? "${fullName.substring(0, 6)}.." : fullName;
    }

    return SideTitleWidget(
      meta: meta,
      space: 4,
      child: Text(text, style: style),
    );
  }

  FlTitlesData get titlesData => FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 30,
            getTitlesWidget: getTitles,
          ),
        ),
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      );

  FlBorderData get borderData => FlBorderData(show: false);

  LinearGradient get _barsGradient => const LinearGradient(
        colors: [
          Color(0xFF2211C2), 
          Color(0xFF00BCD4), 
        ],
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
      );

  List<BarChartGroupData> get barGroups =>
      List.generate(topProducts.length, (i) {
        return BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: topProducts[i].value.toDouble(),
              gradient: _barsGradient,
              width: 16,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(6)),
            )
          ],
          showingTooltipIndicators: [0],
        );
      });
}
