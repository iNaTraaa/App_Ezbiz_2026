import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/analysis/controllers/fnb_analysis_controller.dart';

class FnbOverviewTab extends StatelessWidget {
  final FnbAnalysisController controller = Get.put(FnbAnalysisController());
  FnbOverviewTab({super.key});

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Obx(() {
      if (controller.isLoading.value && controller.performance.value == null) {
        return const Center(
          child: CircularProgressIndicator(color: Color(0xFF2211C2)),
        );
      }

      final perf = controller.performance.value;
      if (perf == null) {
        return const Center(
          child: Text("Không có dữ liệu hiệu suất FnB", style: TextStyle(color: Colors.grey)),
        );
      }

      // Map metrics based on the selected filter
      final filter = controller.selectedFilter.value;
      double revenue = 0.0;
      int volume = 0;
      double growthRevenue = 0.0;
      double growthVolume = 0.0;

      if (filter == "Hôm nay") {
        revenue = perf.doanhThuHomNay.toDouble();
        volume = perf.sanLuongHomNay;
        growthRevenue = perf.growthRevenue1dPercent;
        growthVolume = perf.growthVolume1dPercent;
      } else if (filter == "7 ngày") {
        revenue = perf.doanhThuTuanNay.toDouble();
        volume = perf.sanLuongTuanNay;
        growthRevenue = perf.growthRevenue7dPercent;
        growthVolume = perf.growthVolume7dPercent;
      } else if (filter == "30 ngày") {
        revenue = perf.doanhThuThangNay.toDouble();
        volume = perf.sanLuongThangNay;
        growthRevenue = perf.growthRevenue30dPercent;
        growthVolume = perf.growthVolume30dPercent;
      } else if (filter == "Năm nay") {
        revenue = perf.doanhThuNamNay.toDouble();
        volume = perf.sanLuongNamNay;
        growthRevenue = perf.growthRevenue365dPercent;
        growthVolume = perf.growthVolume365dPercent;
      }

      return RefreshIndicator(
        onRefresh: () => controller.loadAnalysisData(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Tình trạng kinh doanh
              _buildHealthCard(growthRevenue),
              const SizedBox(height: 20),

              // 2. Chỉ số chính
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
                      currencyFormat.format(revenue),
                      Icons.payments_outlined,
                      const Color(0xFF2211C2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildKPICard(
                      "Số lượng đã bán",
                      "$volume",
                      Icons.restaurant_menu,
                      const Color(0xFFFF8C00),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // 3. Chi tiết tăng trưởng
              const Text(
                "Tăng trưởng so với kỳ trước",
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
                    _buildGrowthRow("Tăng trưởng doanh thu", growthRevenue),
                    const Divider(height: 32),
                    _buildGrowthRow("Tăng trưởng sản lượng", growthVolume),
                  ],
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildHealthCard(double growth) {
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
          colors: [color.withValues(alpha: 0.8), color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Colors.white24,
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

  Widget _buildKPICard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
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

  Widget _buildGrowthRow(String label, double percent) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.black87, fontSize: 14)),
        Row(
          children: [
            Icon(
              percent >= 0 ? Icons.trending_up : Icons.trending_down,
              color: percent >= 0 ? Colors.green : Colors.red,
              size: 16,
            ),
            const SizedBox(width: 4),
            Text(
              "${percent >= 0 ? '+' : ''}${percent.toStringAsFixed(1)}%",
              style: TextStyle(
                color: percent >= 0 ? Colors.green : Colors.red,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
