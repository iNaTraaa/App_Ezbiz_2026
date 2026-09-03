import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/table/controllers/fnb_table_controller.dart';
import 'package:ezbiz/modules/fnb/checkout/views/fnb_payment_page.dart';

class OrderConfirmationPage extends StatelessWidget {
  const OrderConfirmationPage({super.key});

  final Color primaryColor = const Color(0xFF2211C2);
  final Color lightBgColor = const Color(0xFFF8F9FD);

  String _formatCurrency(double amount) {
    return NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(amount);
  }

  @override
  Widget build(BuildContext context) {
    final FoodItemController controller = Get.find<FoodItemController>();
    final table = controller.selectedTable.value;
    final total = controller.totalCartAmount;
    final cartList = controller.selectedFoodItems;

    final tableController = Get.isRegistered<FnbTableController>()
        ? Get.find<FnbTableController>()
        : null;
    final matchingTable = tableController?.tables.firstWhereOrNull(
        (t) => t.name == table || t.name == "Bàn $table");

    String tableBadgeText = table;
    if (matchingTable != null) {
      if (matchingTable.mergedTableNames != null &&
          matchingTable.mergedTableNames!.isNotEmpty) {
        tableBadgeText =
            "${matchingTable.name} + ${matchingTable.mergedTableNames!.join(' + ')}";
      } else if (matchingTable.parentTableName != null &&
          matchingTable.parentTableName!.isNotEmpty) {
        tableBadgeText =
            "${matchingTable.parentTableName} + ${matchingTable.name}";
      }
    }

    return Scaffold(
      backgroundColor: lightBgColor,
      appBar: AppBar(
        title: const Text(
          "Xác nhận đơn gọi món",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black, size: 20),
          onPressed: () => Get.back(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Nội dung cuộn ở giữa
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),
                    // Header Icon
                    Center(
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.receipt_long_rounded,
                          color: primaryColor,
                          size: 44,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Title
                    const Center(
                      child: Text(
                        "Xác nhận đơn gọi món",
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Badges
                    Obx(() {
                      final isTakeAway = controller.servingMethod.value == "Mang về";

                      if (isTakeAway) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shopping_bag_rounded, size: 16, color: Color(0xFFE65100)),
                              SizedBox(width: 8),
                              Text(
                                "Mang về",
                                style: TextStyle(
                                  color: Color(0xFFE65100),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Badge Ăn tại chỗ
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.restaurant, size: 16, color: Color(0xFF2E7D32)),
                                SizedBox(width: 8),
                                Text(
                                  "Ăn tại chỗ",
                                  style: TextStyle(
                                    color: Color(0xFF2E7D32),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Badge Bàn
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: primaryColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.table_restaurant_rounded, size: 16, color: primaryColor),
                                const SizedBox(width: 8),
                                Text(
                                  tableBadgeText,
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }),
                    const SizedBox(height: 32),
                    // Section header: Chi tiết món ăn
                    const Text(
                      "Chi tiết món ăn",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Danh sách món ăn
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cartList.length,
                      itemBuilder: (context, index) {
                        final entry = cartList[index];
                        final item = entry.key;
                        final qty = entry.value;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.01),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                            border: Border.all(color: Colors.grey.shade100),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      "x$qty  •  ${_formatCurrency(item.price)}",
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _formatCurrency(item.price * qty),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    // Tổng thanh toán
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Tổng thanh toán",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.black54,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            _formatCurrency(total),
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: primaryColor,
                              fontSize: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Bottom Bar chứa nút hành động cố định ở chân trang
            Container(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200, width: 0.5)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      onPressed: () => Get.back(),
                      child: Text(
                        "Hủy",
                        style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Obx(() {
                      final isLoading = controller.isLoading.value;
                      return ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        onPressed: isLoading
                            ? null
                            : () async {
                                final isTakeAway = controller.servingMethod.value == "Mang về";
                                final createdOrder = await controller.submitOrder();
                                
                                if (createdOrder != null) {
                                  // Tải lại sơ đồ bàn trên Backend
                                  if (!isTakeAway && Get.isRegistered<FnbTableController>()) {
                                    Get.find<FnbTableController>().loadTables();
                                  }

                                  // Get.snackbar(
                                  //   "Thành công",
                                  //   isTakeAway
                                  //       ? "Đơn mang đi đã được ghi nhận thành công!"
                                  //       : "Đơn gọi món tại $table đã được ghi nhận thành công!",
                                  //   backgroundColor: Colors.green,
                                  //   colorText: Colors.white,
                                  //   margin: const EdgeInsets.all(15),
                                  // );
                                  
                                  // Quay lại 2 màn hình (Tắt Xác nhận & Tắt Đặt món)
                                  Navigator.pop(context);
                                  Navigator.pop(context);

                                  if (isTakeAway) {
                                    final String orderId = createdOrder['id'] ?? createdOrder['_id'] ?? '';
                                    final String orderCode = createdOrder['orderCode'] ?? '';
                                    final double totalAmount = (createdOrder['totalAmount'] as num?)?.toDouble() ?? 0.0;
                                    final List<dynamic> items = createdOrder['items'] as List<dynamic>? ?? [];

                                    // Đi thẳng tới màn hình thanh toán FnB
                                    Get.to(() => FnbPaymentPage(
                                      orderId: orderId,
                                      orderCode: orderCode,
                                      totalAmount: totalAmount,
                                      tableName: "Mang đi",
                                      items: items,
                                    ));
                                  }
                                } else {
                                  Get.snackbar(
                                    "Thất bại",
                                    "Gửi đơn gọi món thất bại. Vui lòng kiểm tra lại!",
                                    backgroundColor: Colors.redAccent,
                                    colorText: Colors.white,
                                    margin: const EdgeInsets.all(15),
                                  );
                                }
                              },
                        child: isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                "Xác nhận",
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
