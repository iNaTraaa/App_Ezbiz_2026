import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/analysis/models/product_compare_price_model.dart';
import 'package:ezbiz/modules/analysis/views/all_price_recommendations_page.dart';
import 'package:ezbiz/modules/analysis/widgets/product_compare_card.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:get/get.dart';

class OverviewAnalyticsPage extends StatelessWidget {
  final List<OrderModel> orders;
  final String filter;

  const OverviewAnalyticsPage({
    super.key,
    required this.orders,
    required this.filter,
  });

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    // Tính toán trực tiếp từ danh sách orders như thiết kế ban đầu
    final metrics = _calculateMetrics();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHealthCard(metrics),
          const SizedBox(height: 20),
          _buildKPISection(metrics, currencyFormat),
          const SizedBox(height: 24),
          _buildComparisonSection(metrics, currencyFormat),
          const SizedBox(height: 24),
          _buildMarketComparison(metrics, currencyFormat),
          const SizedBox(height: 24),
          _buildProductPriceComparisonSection(currencyFormat),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildHealthCard(Map<String, dynamic> metrics) {
    final double growth = metrics['growthRate'] ?? 0.0;
    String status = "Ổn định";
    Color color = Colors.blue;
    IconData icon = Icons.trending_flat;

    if (growth > 10) {
      status = "Tăng trưởng mạnh";
      color = Colors.green;
      icon = Icons.trending_up;
    } else if (growth > 0) {
      status = "Đang phát triển";
      color = Colors.lightGreen;
      icon = Icons.trending_up;
    } else if (growth < 0) {
      status = "Cần chú ý";
      color = Colors.orange;
      icon = Icons.trending_down;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.8), color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Tình trạng kinh doanh",
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                Text(
                  status,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "${growth >= 0 ? '+' : ''}${growth.toStringAsFixed(1)}%",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text(
                "so với trước",
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKPISection(Map<String, dynamic> metrics, NumberFormat format) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Chỉ số chính",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildKPICard(
                "Doanh thu",
                format.format(metrics['currentRevenue'] ?? 0.0),
                Icons.payments_outlined,
                const Color(0xFF2211C2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKPICard(
                "Đơn hàng",
                "${metrics['currentOrderCount'] ?? 0}",
                Icons.shopping_bag_outlined,
                const Color(0xFFFF8C00),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKPICard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonSection(
      Map<String, dynamic> metrics, NumberFormat format) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "So sánh doanh thu",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            children: [
              _buildComparisonRow(
                "Kỳ trước",
                (metrics['prevRevenue'] as num?)?.toDouble() ?? 0.0,
                (metrics['currentRevenue'] as num?)?.toDouble() ?? 0.0,
                format,
              ),
              const Divider(height: 32),
              _buildComparisonRow(
                "Cùng kỳ năm trước",
                (metrics['lastYearRevenue'] as num?)?.toDouble() ?? 0.0,
                (metrics['currentRevenue'] as num?)?.toDouble() ?? 0.0,
                format,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildComparisonRow(
      String label, double prev, double current, NumberFormat format) {
    final double diff = current - prev;
    final double percent =
        prev == 0 ? (current > 0 ? 100.0 : 0.0) : (diff / prev) * 100;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: const TextStyle(color: Colors.grey, fontSize: 14)),
            Text(
              "${percent >= 0 ? '+' : ''}${percent.toStringAsFixed(1)}%",
              style: TextStyle(
                color: percent >= 0 ? Colors.green : Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(format.format(prev),
                      style: const TextStyle(fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: 1.0,
                      backgroundColor: Colors.grey.shade200,
                      color: Colors.grey.shade400,
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(format.format(current),
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2211C2))),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: current >= prev
                          ? 1.0
                          : (prev == 0 ? 0.0 : current / prev),
                      backgroundColor: Colors.grey.shade200,
                      color: const Color(0xFF2211C2),
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMarketComparison(
      Map<String, dynamic> metrics, NumberFormat format) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Phân tích thị trường",
          style: TextStyle(
              fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.blue.shade50, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2211C2).withOpacity(0.04),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.insights_rounded,
                      color: Colors.green,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Tốc độ tăng trưởng",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "Đánh giá hiệu suất kinh doanh thời gian qua",
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                      fontSize: 14, color: Colors.black87, height: 1.6),
                  children: [
                    TextSpan(
                        text:
                            "Tình hình kinh doanh của cửa hàng bạn đang ghi nhận mức tăng trưởng vô cùng ấn tượng. Hiện tại, tốc độ tăng trưởng của cửa hàng đang "),
                    TextSpan(
                      text: "cao hơn 3.6%",
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    TextSpan(text: " so với bình quân thị trường ngoài kia."),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Divider(color: Colors.grey.shade100, thickness: 1.5),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline_rounded,
                    color: Colors.orange,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Khuyến nghị từ EZBIZ: Nhóm mặt hàng Gia vị và Đồ uống đang có sức mua mạnh mẽ. Hãy cân nhắc nhập thêm hàng để tối ưu hóa lợi nhuận trong mùa mua sắm này.",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Map<String, dynamic> _calculateMetrics() {
    final DateTime now = DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);

    List<OrderModel> currentOrders = [];
    List<OrderModel> prevOrders = [];
    List<OrderModel> lastYearOrders = [];

    if (filter == "Hôm nay") {
      currentOrders = orders
          .where((o) =>
              o.createdAt.isAfter(todayStart) ||
              o.createdAt.isAtSameMomentAs(todayStart))
          .toList();
      final DateTime yesterdayStart =
          todayStart.subtract(const Duration(days: 1));
      prevOrders = orders
          .where((o) =>
              o.createdAt.isAfter(yesterdayStart) &&
              o.createdAt.isBefore(todayStart))
          .toList();
    } else if (filter == "7 ngày") {
      final DateTime start = now.subtract(const Duration(days: 7));
      currentOrders = orders.where((o) => o.createdAt.isAfter(start)).toList();
      final DateTime prevStart = start.subtract(const Duration(days: 7));
      prevOrders = orders
          .where((o) =>
              o.createdAt.isAfter(prevStart) && o.createdAt.isBefore(start))
          .toList();
    } else if (filter == "30 ngày") {
      final DateTime start = now.subtract(const Duration(days: 30));
      currentOrders = orders.where((o) => o.createdAt.isAfter(start)).toList();
      final DateTime prevStart = start.subtract(const Duration(days: 30));
      prevOrders = orders
          .where((o) =>
              o.createdAt.isAfter(prevStart) && o.createdAt.isBefore(start))
          .toList();
    } else if (filter == "Năm nay") {
      final DateTime yearStart = DateTime(now.year, 1, 1);
      currentOrders = orders
          .where((o) =>
              o.createdAt.isAfter(yearStart) ||
              o.createdAt.isAtSameMomentAs(yearStart))
          .toList();
      final DateTime lastYearStart = DateTime(now.year - 1, 1, 1);
      prevOrders = orders
          .where((o) =>
              o.createdAt.isAfter(lastYearStart) &&
              o.createdAt.isBefore(yearStart))
          .toList();
      lastYearOrders = prevOrders;
    }

    if (filter != "Năm nay") {
      final DateTime lastYearCurrentStart =
          DateTime(now.year - 1, now.month, now.day);
      DateTime lastYearPeriodStart;
      if (filter == "Hôm nay") {
        lastYearPeriodStart = lastYearCurrentStart;
      } else if (filter == "7 ngày") {
        lastYearPeriodStart =
            lastYearCurrentStart.subtract(const Duration(days: 7));
      } else {
        lastYearPeriodStart =
            lastYearCurrentStart.subtract(const Duration(days: 30));
      }
      lastYearOrders = orders
          .where((o) =>
              o.createdAt.isAfter(lastYearPeriodStart) &&
              o.createdAt
                  .isBefore(lastYearCurrentStart.add(const Duration(days: 1))))
          .toList();
    }

    final double currentRevenue = currentOrders
        .where((o) => o.status == 'completed')
        .fold(0.0, (sum, item) => sum + item.totalAmount);
    final double prevRevenue = prevOrders
        .where((o) => o.status == 'completed')
        .fold(0.0, (sum, item) => sum + item.totalAmount);
    final double lastYearRevenue = lastYearOrders
        .where((o) => o.status == 'completed')
        .fold(0.0, (sum, item) => sum + item.totalAmount);

    final double growthRate = prevRevenue == 0
        ? (currentRevenue > 0 ? 100.0 : 0.0)
        : ((currentRevenue - prevRevenue) / prevRevenue) * 100;

    return {
      'currentRevenue': currentRevenue,
      'prevRevenue': prevRevenue,
      'lastYearRevenue': lastYearRevenue,
      'currentOrderCount': currentOrders.length,
      'growthRate': growthRate,
    };
  }

  Widget _buildProductPriceComparisonSection(NumberFormat format) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "Khuyến nghị tối ưu giá bán",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            TextButton(
              onPressed: () => Get.to(() => const AllPriceRecommendationsPage()),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF2211C2),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Row(
                children: [
                  Text(
                    "Xem tất cả",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward_ios_rounded, size: 12),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('product_compare_prices')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: CircularProgressIndicator(),
                ),
              );
            }

            if (snapshot.hasError) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade100),
                ),
                child: Center(
                  child: Text(
                    "Không thể tải dữ liệu so sánh giá",
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
              );
            }

            final docs = snapshot.data?.docs ?? [];
            final List<ProductComparePriceModel> validProducts = docs
                .map((doc) => ProductComparePriceModel.fromMap(
                      doc.data() as Map<String, dynamic>,
                      doc.id,
                    ))
                .where((p) => p.action.toUpperCase() != 'SET_NEW')
                .toList();

            if (validProducts.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade100),
                ),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.check_circle_outline_rounded,
                          size: 40, color: Colors.green.shade400),
                      const SizedBox(height: 8),
                      Text(
                        "Tất cả giá bán hiện tại đều đang tối ưu!",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Không có đề xuất thay đổi giá.",
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                ),
              );
            }

            // Shuffle and show exactly 5 products
            final List<ProductComparePriceModel> shuffledList = List.from(validProducts)..shuffle();
            final displayedProducts = shuffledList.take(5).toList();

            return Column(
              children: displayedProducts.map((product) {
                return ProductCompareCard(product: product, format: format);
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
