import 'package:ezbiz/core/widgets/pdf_invoice_service.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/import_export/controllers/transaction_controller.dart';
import 'package:ezbiz/modules/checkout/services/order_service.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class TransactionDetailPage extends StatelessWidget {
  // Đổi từ 1 giao dịch sang 1 danh sách (1 Phiếu Hóa Đơn)
  final List<InventoryTransaction> invoiceGroup;

  const TransactionDetailPage({super.key, required this.invoiceGroup});

  @override
  Widget build(BuildContext context) {
    if (invoiceGroup.isEmpty) return const Scaffold();

    // Lấy thông tin chung từ sản phẩm đầu tiên trong phiếu
    InventoryTransaction firstItem = invoiceGroup.first;
    bool isImport = firstItem.type == 'import';

    // Tính tổng tiền và tổng số lượng của cả hóa đơn
    double totalInvoiceValue =
        invoiceGroup.fold(0, (sum, item) => sum + item.totalValue);
    int totalQuantity =
        invoiceGroup.fold(0, (sum, item) => sum + item.quantity);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Get.back(),
        ),
        title: const Text("Chi tiết hóa đơn",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        actions: [
          // Nút xóa TOÀN BỘ hóa đơn
          // IconButton(
          //   icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
          //   onPressed: () => _confirmDeleteTransaction(context),
          // ),
          IconButton(
            icon: const Icon(Icons.share_rounded, color: Color(0xFF2211C2)),
            onPressed: () {
              // Tạm thời truyền firstItem để không báo lỗi.
              PdfInvoiceService.createAndShareInvoice(invoiceGroup);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Thẻ Tóm tắt Hóa đơn
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: const Color(0xFFF9EFFF),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Column(
                children: [
                  Icon(
                    isImport
                        ? Icons.move_to_inbox_rounded
                        : Icons.outbox_rounded,
                    size: 50,
                    color: isImport ? Colors.green : Colors.orange,
                  ),
                  const SizedBox(height: 15),
                  Text(
                    isImport ? "PHIẾU NHẬP KHO (+)" : "PHIẾU XUẤT KHO (-)",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isImport ? Colors.green : Colors.orange,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "${NumberFormat('#,###').format(totalInvoiceValue)} VNĐ",
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2211C2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Thông tin chung
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(25),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow(
                      "Thời gian",
                      DateFormat('HH:mm - dd/MM/yyyy')
                          .format(firstItem.timestamp)),
                  _buildDivider(),
                  _buildDetailRow("Tổng số lượng", "$totalQuantity sản phẩm"),
                  _buildDivider(),
                  _buildDetailRow("Mã giao dịch (Ref)",
                      firstItem.id.substring(0, 8).toUpperCase(),
                      isSmall: true),

                  const SizedBox(height: 15),
                  const Text("Danh sách sản phẩm:",
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Colors.black87)),
                  const SizedBox(height: 10),

                  // In ra danh sách các món trong hóa đơn này
                  ...invoiceGroup
                      .map((item) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                      "• ${item.productName} (x${item.quantity})",
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500)),
                                ),
                                Text(
                                    "${NumberFormat('#,###').format(item.totalValue)} đ",
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ))
                      .toList(),
                ],
              ),
            ),
            const SizedBox(height: 25),

            // Phần Ghi chú
            if (firstItem.note.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Ghi chú:",
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.grey)),
                    const SizedBox(height: 10),
                    Text(
                      firstItem.note,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                  ],
                ),
              ),
            if (firstItem.orderId != null && firstItem.orderId!.isNotEmpty) ...[
              const SizedBox(height: 25),
              FutureBuilder<OrderModel?>(
                future: OrderService.getOrderById(firstItem.orderId!),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  if (snapshot.hasError ||
                      !snapshot.hasData ||
                      snapshot.data == null) {
                    return const SizedBox.shrink();
                  }

                  final order = snapshot.data!;
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F8FF),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Đơn hàng: ${order.orderCode}",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.blue.shade900,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: order.status == 'completed'
                                    ? Colors.green.shade100
                                    : (order.status == 'cancelled'
                                        ? Colors.red.shade100
                                        : Colors.orange.shade100),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                order.status == 'completed'
                                    ? "Thành công"
                                    : (order.status == 'cancelled'
                                        ? "Đã hủy"
                                        : "Chờ thanh toán"),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: order.status == 'completed'
                                      ? Colors.green.shade800
                                      : (order.status == 'cancelled'
                                          ? Colors.red.shade800
                                          : Colors.orange.shade800),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          "Khách hàng: ${order.customerId ?? 'Khách lẻ'}",
                          style: const TextStyle(
                              fontSize: 14, color: Colors.black87),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Tổng tiền: ${NumberFormat('#,###').format(order.totalAmount)} VNĐ",
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value,
      {bool isBold = false, bool isSmall = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 15)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: isSmall ? 12 : 16,
                fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
                color: isSmall ? Colors.grey : Colors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() => Divider(color: Colors.grey.shade200, height: 1);

  // Logic xóa TOÀN BỘ hóa đơn
  void _confirmDeleteTransaction(BuildContext context) {
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Colors.redAccent, size: 50),
              const SizedBox(height: 20),
              Text("Xóa hóa đơn (${invoiceGroup.length} món)?",
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text(
                "Lưu ý: Việc xóa hóa đơn này sẽ xóa toàn bộ các sản phẩm bên trong nhưng không tự động hoàn trả số lượng vào kho.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 30),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Get.back(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15)),
                      ),
                      child: const Text("Hủy"),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        // Chạy vòng lặp xóa tất cả ID trong nhóm
                        for (var item in invoiceGroup) {
                          TransactionController().deleteTransaction(item.id);
                        }
                        Get.back();
                        Get.back();
                        Get.snackbar(
                            "Thành công", "Đã xóa toàn bộ phiếu giao dịch",
                            backgroundColor: Colors.green,
                            colorText: Colors.white);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15)),
                      ),
                      child: const Text("Xóa ngay",
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
}
