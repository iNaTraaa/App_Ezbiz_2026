import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/import_export/views/stock_transaction_page.dart';
import 'package:ezbiz/modules/import_export/views/transaction_detail_page.dart';
import 'package:ezbiz/modules/import_export/controllers/transaction_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class InventoryHistoryPage extends StatelessWidget {
  const InventoryHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Get.back(),
        ),
        title: const Text(
          "Lịch sử Nhập/Xuất",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),

      // Button thêm giao dịch (FAB) - Đồng nhất với AllProductsPage
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF2211C2), // Màu tím xanh chủ đạo
        onPressed: () => Get.to(() => const StockTransactionPage()),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),

      body: StreamBuilder<List<InventoryTransaction>>(
        stream: TransactionController()
            .transactionHistory, // Lấy từ TransactionController
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text("Chưa có lịch sử giao dịch nào."));
          }

          final transactions = snapshot.data!;

          return ListView.builder(
            // Padding dưới 80 để không bị nút FAB che khuất thẻ cuối cùng
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            itemCount: transactions.length,
            itemBuilder: (context, index) {
              final trans = transactions[index];
              return GestureDetector(
                onTap: () =>
                    Get.to(() => TransactionDetailPage(transaction: trans)),
                child: _buildHistoryCard(trans),
              );
            },
          );
        },
      ),
    );
  }

  // --- UI: Thẻ lịch sử theo phong cách tím nhạt ---
  Widget _buildHistoryCard(InventoryTransaction trans) {
    bool isImport = trans.type == 'import';

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF9EFFF), // Màu tím hồng nhạt đặc trưng
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        children: [
          _buildInfoRow("Sản phẩm:", trans.productName, isBold: true),
          const SizedBox(height: 8),
          _buildInfoRow("Thời gian:",
              DateFormat('HH:mm - dd/MM/yyyy').format(trans.timestamp)),
          const SizedBox(height: 8),

          // Loại giao dịch kèm số lượng cụ thể (+/-)
          _buildInfoRow(
            "Giao dịch:",
            isImport
                ? "Nhập kho (+${trans.quantity})"
                : "Xuất kho (-${trans.quantity})",
            valueColor: isImport ? Colors.green : Colors.redAccent,
            isBold: true,
          ),
          const SizedBox(height: 8),

          // Hiển thị số lượng tồn thực tế sau thời điểm giao dịch này
          _buildInfoRow(
            "Tồn kho sau GD:",
            "${trans.stockAfter} sản phẩm",
            valueColor: Colors.blueGrey,
          ),
          const SizedBox(height: 8),

          // Giá trị bằng tiền
          _buildInfoRow(
            "Giá trị giao dịch:",
            "${NumberFormat('#,###').format(trans.totalValue)} VNĐ",
            isBold: true,
            valueColor: const Color(0xFF2211C2),
          ),

          if (trans.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildInfoRow("Ghi chú:", trans.note),
          ]
        ],
      ),
    );
  }

  // Widget hiển thị thông tin theo hàng, căn lề thẳng hàng 130px
  Widget _buildInfoRow(String label, String value,
      {bool isBold = false, Color? valueColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130, // Cố định chiều rộng nhãn để căn lề đều
          child: Text(
            label,
            style: const TextStyle(color: Colors.black87, fontSize: 14),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: valueColor ?? Colors.black,
              fontSize: 14,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }
}
