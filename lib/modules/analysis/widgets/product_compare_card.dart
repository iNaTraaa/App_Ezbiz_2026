import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/analysis/models/product_compare_price_model.dart';

class ProductCompareCard extends StatelessWidget {
  final ProductComparePriceModel product;
  final NumberFormat format;

  const ProductCompareCard({
    super.key,
    required this.product,
    required this.format,
  });

  @override
  Widget build(BuildContext context) {
    // Format date time
    String timeStr = "";
    if (product.updatedAt != null) {
      timeStr = DateFormat('dd/MM/yyyy HH:mm').format(product.updatedAt!);
    }

    // Dynamic styling based on action
    Color borderColor = Colors.grey.shade200;
    Color badgeBgColor = Colors.grey.shade50;
    Color badgeTextColor = Colors.grey.shade700;
    String badgeText = "";

    final action = product.action.toUpperCase();
    if (action == 'UP') {
      borderColor = Colors.orange.shade200;
      badgeBgColor = Colors.orange.shade50;
      badgeTextColor = Colors.orange.shade800;
      badgeText = "Thấp hơn ${product.appVsMarket.abs().toStringAsFixed(1)}%";
    } else if (action == 'DOWN') {
      borderColor = Colors.blue.shade200;
      badgeBgColor = Colors.blue.shade50;
      badgeTextColor = Colors.blue.shade800;
      badgeText = "Cao hơn ${product.appVsMarket.toStringAsFixed(1)}%";
    } else if (action == 'STABLE') {
      borderColor = Colors.green.shade200;
      badgeBgColor = Colors.green.shade50;
      badgeTextColor = Colors.green.shade800;
      badgeText = product.appVsMarket == 0
          ? "Tối ưu"
          : "Tối ưu (${product.appVsMarket > 0 ? '+' : ''}${product.appVsMarket.toStringAsFixed(1)}%)";
    } else if (action == 'SET_NEW') {
      borderColor = Colors.purple.shade200;
      badgeBgColor = Colors.purple.shade50;
      badgeTextColor = Colors.purple.shade800;
      badgeText = "Sản phẩm mới";
    } else {
      borderColor = Colors.grey.shade300;
      badgeBgColor = Colors.grey.shade100;
      badgeTextColor = Colors.grey.shade700;
      badgeText = "${product.appVsMarket > 0 ? '+' : ''}${product.appVsMarket.toStringAsFixed(1)}%";
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  product.productName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: badgeTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Price Info Grid
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildPriceColumn("Giá của bạn", product.currentAppPrice, Colors.black87, isBold: true),
              _buildPriceColumn("Thị trường", product.marketPrice, Colors.grey.shade600),
              _buildPriceColumn("Đề xuất mới", product.suggestedPrice, const Color(0xFF2211C2), isBold: true),
            ],
          ),
          if (product.reason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blueGrey.shade50.withOpacity(0.5),
                borderRadius: BorderRadius.circular(8),
                border: const Border(
                  left: BorderSide(
                    color: Color(0xFF2211C2),
                    width: 3,
                  ),
                ),
              ),
              child: Text(
                product.reason,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.blueGrey.shade800,
                  height: 1.4,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
          if (timeStr.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                "Cập nhật: $timeStr",
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey.shade400,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPriceColumn(String label, double price, Color valueColor, {bool isBold = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
        const SizedBox(height: 2),
        Text(
          format.format(price),
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
