import 'package:ezbiz/modules/checkout/models/order_model.dart';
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
            productIdToName[pid] = item.productName;
          }
        }
      }
    }

    // Sắp xếp lấy 5 sản phẩm bán chạy nhất
    var sortedEntries = productStats.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    var topProducts = sortedEntries.take(5).toList();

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
                // Biểu đồ tròn dạng Donut
                Container(
                  height: 350,
                  padding: const EdgeInsets.only(top: 20, right: 10, left: 10, bottom: 10),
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
                      final chartData = topProducts
                          .map(
                              (e) => MapEntry(nameMap[e.key] ?? e.key, e.value))
                          .toList();
                      return _ProductPieChart(topProducts: chartData);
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

// code fl_chart cho biểu đồ bánh (Pie/Donut Chart) sản phẩm
class _ProductPieChart extends StatefulWidget {
  final List<MapEntry<String, int>> topProducts;

  const _ProductPieChart({required this.topProducts});

  @override
  State<_ProductPieChart> createState() => _ProductPieChartState();
}

class _ProductPieChartState extends State<_ProductPieChart> {
  int touchedIndex = -1;

  // Bảng màu sang trọng cho 5 sản phẩm
  final List<Color> sectionColors = const [
    Color(0xFF2211C2), // Indigo chính
    Color(0xFF4A3AFF), // Royal Blue
    Color(0xFF10B981), // Emerald Teal
    Color(0xFFFF8C00), // Dark Orange
    Color(0xFF8B5CF6), // Purple Accent
  ];

  @override
  Widget build(BuildContext context) {
    final totalQty = widget.topProducts.fold<int>(0, (sum, item) => sum + item.value);

    return Column(
      children: [
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  pieTouchData: PieTouchData(
                    touchCallback: (FlTouchEvent event, pieTouchResponse) {
                      setState(() {
                        if (!event.isInterestedForInteractions ||
                            pieTouchResponse == null ||
                            pieTouchResponse.touchedSection == null) {
                          touchedIndex = -1;
                          return;
                        }
                        touchedIndex = pieTouchResponse
                            .touchedSection!.touchedSectionIndex;
                      });
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  sectionsSpace: 3,
                  centerSpaceRadius: 50,
                  sections: _showingSections(totalQty),
                ),
              ),
              // Văn bản ở trung tâm hình Donut
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    touchedIndex >= 0 && touchedIndex < widget.topProducts.length
                        ? "${(totalQty == 0 ? 0.0 : (widget.topProducts[touchedIndex].value / totalQty) * 100).toStringAsFixed(1)}%"
                        : "TOP 5",
                    style: TextStyle(
                      fontSize: touchedIndex >= 0 ? 18 : 14,
                      fontWeight: FontWeight.bold,
                      color: touchedIndex >= 0
                          ? sectionColors[touchedIndex % sectionColors.length]
                          : const Color(0xFF2211C2),
                    ),
                  ),
                  if (touchedIndex >= 0 && touchedIndex < widget.topProducts.length)
                    Text(
                      "${widget.topProducts[touchedIndex].value} SP",
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    )
                  else
                    const Text(
                      "Sản phẩm",
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Chú thích các phần biểu đồ
        Wrap(
          spacing: 24,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: List.generate(widget.topProducts.length, (index) {
            final entry = widget.topProducts[index];
            final color = sectionColors[index % sectionColors.length];
            final percent = totalQty == 0 ? 0.0 : (entry.value / totalQty) * 100;
            final isTouched = index == touchedIndex;
            
            return MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    if (touchedIndex == index) {
                      touchedIndex = -1;
                    } else {
                      touchedIndex = index;
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isTouched ? color.withOpacity(0.08) : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isTouched ? color.withOpacity(0.3) : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        entry.key.length > 12 ? "${entry.key.substring(0, 10)}.." : entry.key,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isTouched ? FontWeight.bold : FontWeight.w600,
                          color: isTouched ? color : Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        "(${percent.toStringAsFixed(0)}%)",
                        style: TextStyle(
                          fontSize: 10,
                          color: isTouched ? color : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  List<PieChartSectionData> _showingSections(int totalQty) {
    return List.generate(widget.topProducts.length, (i) {
      final isTouched = i == touchedIndex;
      final fontSize = isTouched ? 14.0 : 11.0;
      final radius = isTouched ? 45.0 : 38.0;
      final value = widget.topProducts[i].value.toDouble();
      final color = sectionColors[i % sectionColors.length];
      final double percent = totalQty == 0 ? 0 : (value / totalQty) * 100;

      return PieChartSectionData(
        color: color,
        value: value,
        title: '${percent.toStringAsFixed(0)}%',
        radius: radius,
        titleStyle: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: Colors.white,
          shadows: const [
            Shadow(color: Colors.black45, blurRadius: 2),
          ],
        ),
      );
    });
  }
}
