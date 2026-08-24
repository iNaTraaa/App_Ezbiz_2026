import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/analysis/controllers/fnb_analysis_controller.dart';
import 'package:ezbiz/modules/analysis/models/fnb_chart_model.dart';

class FnbRankingTab extends StatelessWidget {
  final FnbAnalysisController controller = Get.put(FnbAnalysisController());
  FnbRankingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Obx(() {
      if (controller.isLoading.value && controller.charts.value == null) {
        return const Center(
          child: CircularProgressIndicator(color: Color(0xFF2211C2)),
        );
      }

      final rankings = controller.activeFoodRankings;
      final filter = controller.selectedFilter.value;

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Top món ăn bán chạy nhất ($filter)",
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
                Text(
                  "Tổng số: ${rankings.length}",
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          Expanded(
            child: rankings.isEmpty
                ? const Center(
                    child: Text("Chưa có dữ liệu xếp hạng món ăn", style: TextStyle(color: Colors.grey)),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: rankings.length,
                    itemBuilder: (context, index) {
                      final item = rankings[index];
                      final rank = index + 1;

                      Color badgeColor;
                      if (rank == 1) {
                        badgeColor = const Color(0xFFFFD700); // Gold
                      } else if (rank == 2) {
                        badgeColor = const Color(0xFFC0C0C0); // Silver
                      } else if (rank == 3) {
                        badgeColor = const Color(0xFFCD7F32); // Bronze
                      } else {
                        badgeColor = Colors.grey.shade400;
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade100),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 6,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            // Huy hiệu thứ hạng
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: badgeColor,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                "$rank",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Thông tin món ăn
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.foodItemName,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    "Đã bán: ${item.totalQty} phần",
                                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            // Doanh thu thu được
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  currencyFormat.format(item.totalRevenue),
                                  style: const TextStyle(
                                    color: Color(0xFF2211C2),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const Text(
                                  "doanh thu",
                                  style: TextStyle(color: Colors.grey, fontSize: 11),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    });
  }
}
