import 'package:ezbiz/core/widgets/pdf_invoice_service.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/import_export/controllers/transaction_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class TransactionDetailPage extends StatelessWidget {
  final InventoryTransaction transaction;

  const TransactionDetailPage({super.key, required this.transaction});

  @override
  Widget build(BuildContext context) {
    bool isImport = transaction.type == 'import';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Get.back(),
        ),
        title: const Text("Chi tiết giao dịch",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        actions: [
          // Nút xóa giao dịch nếu nhập nhầm
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            onPressed: () => _confirmDeleteTransaction(context),
          ),
          // const SizedBox(width: 10),
          IconButton(
            icon: const Icon(Icons.share_rounded, color: Color(0xFF2211C2)),
            onPressed: () {
              PdfInvoiceService.createAndShareInvoice(transaction);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // 1. Thẻ Tóm tắt (Màu tím nhạt đồng bộ)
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
                    isImport ? "NHẬP KHO (+)" : "XUẤT KHO (-)",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isImport ? Colors.green : Colors.orange,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "${NumberFormat('#,###').format(transaction.totalValue)} VNĐ",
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

            // 2. Danh sách thông tin chi tiết
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(25),
              ),
              child: Column(
                children: [
                  _buildDetailRow("Sản phẩm", transaction.productName,
                      isBold: true),
                  _buildDivider(),
                  _buildDetailRow(
                      "Thời gian",
                      DateFormat('HH:mm - dd/MM/yyyy')
                          .format(transaction.timestamp)),
                  _buildDivider(),
                  _buildDetailRow(
                      "Số lượng", "${transaction.quantity} sản phẩm"),
                  _buildDivider(),
                  _buildDetailRow("Đơn giá lúc thực hiện",
                      "${NumberFormat('#,###').format(transaction.priceAtTime)} đ"),
                  _buildDivider(),
                  _buildDetailRow("Mã giao dịch", transaction.id.toUpperCase(),
                      isSmall: true),
                ],
              ),
            ),
            const SizedBox(height: 25),

            // 3. Phần Ghi chú
            if (transaction.note.isNotEmpty)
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
                      transaction.note,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                  ],
                ),
              ),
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

  // --- Logic xóa giao dịch (Sử dụng Dialog đẹp bạn đã làm) ---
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
              const Text("Xóa lịch sử này?",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text(
                "Lưu ý: Việc xóa lịch sử này chỉ xóa thông tin ghi chép, không tự động hoàn trả số lượng vào kho. Bạn có chắc chắn muốn xóa?",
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
                        TransactionController()
                            .deleteTransaction(transaction.id);
                        Get.back(); // Đóng dialog
                        Get.back(); // Quay về trang lịch sử
                        Get.snackbar("Thành công", "Đã xóa bản ghi giao dịch",
                            backgroundColor: Colors.black87,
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
