import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class ProductRankingPage extends StatelessWidget {
  final List<OrderModel> data;
  const ProductRankingPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    // Gom nhóm số lượng bán theo productId
    Map<String, int> productStats = {};
    Map<String, String> productIdToName = {};
    for (var order in data) {
      if (order.status == 'completed') {
        for (var item in order.items) {
          final pid = item.productId;
          productStats[pid] = (productStats[pid] ?? 0) + item.quantity;
          // Lưu lại tên cũ để fallback nếu không tìm thấy tên mới
          if (!productIdToName.containsKey(pid)) {
            productIdToName[pid] = item.productName ?? "Sản phẩm ẩn";
          }
        }
      }
    }

    // Sắp xếp lấy 5 sản phẩm bán chạy nhất
    var sortedEntries = productStats.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    var topProducts = sortedEntries.take(5).toList();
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
                // Biểu đồ
                Container(
                  height: 300,
                  padding: const EdgeInsets.only(top: 20, right: 10, left: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: FutureBuilder<Map<String, String>>(
                    future: _fetchProductNames(
                        topProducts.map((e) => e.key).toList(),
                        productIdToName),
                    builder: (context, snapshot) {
                      final nameMap = snapshot.data ?? productIdToName;
                      // Truyền tên mới nhất vào BarChart
                      final chartData = topProducts
                          .map(
                              (e) => MapEntry(nameMap[e.key] ?? e.key, e.value))
                          .toList();
                      return _BarChart(
                          topProducts: chartData, maxY: maxQty + 2);
                    },
                  ),
                ),
                const SizedBox(height: 25),
                const Text(
                  "Chi tiết số lượng",
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                FutureBuilder<Map<String, String>>(
                  future: _fetchProductNames(
                      topProducts.map((e) => e.key).toList(), productIdToName),
                  builder: (context, snapshot) {
                    final nameMap = snapshot.data ?? productIdToName;
                    return Column(
                      children: topProducts
                          .map((e) => _buildDetailItem(
                              nameMap[e.key] ?? e.key, e.value))
                          .toList(),
                    );
                  },
                ),
              ],
            ),
    );
  }

  // Lấy tên mới nhất từ kho cho danh sách productId
  Future<Map<String, String>> _fetchProductNames(
      List<String> ids, Map<String, String> fallback) async {
    final controller = ProductController();
    Map<String, String> result = Map.from(fallback);
    for (final id in ids) {
      try {
        final name = await controller.getProductNameById(id);
        if (name != null && name.isNotEmpty) {
          result[id] = name;
        }
      } catch (_) {}
    }
    return result;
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
