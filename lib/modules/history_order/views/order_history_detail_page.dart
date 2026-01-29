import 'package:ezbiz/core/widgets/pdf_invoice_service.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class OrderDetailPage extends StatelessWidget {
  final OrderModel order;

  const OrderDetailPage({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    // In ra tên các sản phẩm nếu có
    for (var item in order.items) {}
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
    final currencyFormat = NumberFormat('#,###', 'vi_VN');

    return Scaffold(
      backgroundColor: const Color(0xFFF1F4F8),
      appBar: AppBar(
        title: Text("Chi tiết ${order.orderCode ?? 'Đơn hàng'}"),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thẻ trạng thái đơn hàng
            _buildStatusCard(order),
            const SizedBox(height: 20),

            // Thông tin khách hàng & Thời gian
            _buildSectionTitle("Thông tin chung"),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                children: [
                  _buildInfoRow("Mã đơn hàng", order.orderCode ?? "N/A"),
                  const Divider(height: 24),
                  _buildInfoRow(
                      "Khách hàng", order.customerId ?? "Khách vãng lai"),
                  const Divider(height: 24),
                  _buildInfoRow(
                      "Thời gian lập", dateFormat.format(order.createdAt)),
                  const Divider(height: 24),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Danh sách sản phẩm
            _buildSectionTitle("Danh sách sản phẩm"),
            _buildProductList(currencyFormat), // Gọi hàm cập nhật tiền
            const SizedBox(height: 20),

            // Tổng kết số tiền
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2211C2),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "TỔNG THANH TOÁN",
                    style: TextStyle(
                        color: Colors.white70, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    "${currencyFormat.format(order.totalAmount)}đ",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Nút tác vụ
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await PdfInvoiceService.createAndShareOrder(order);
                    },
                    icon: const Icon(Icons.print),
                    label: const Text("In hóa đơn"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await PdfInvoiceService.createAndShareOrder(order);
                    },
                    icon: const Icon(Icons.share),
                    label: const Text("Chia sẻ"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4B39EF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCard(OrderModel order) {
    bool isCompleted = order.status == 'completed';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (isCompleted ? Colors.green : Colors.orange).withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
            color:
                (isCompleted ? Colors.green : Colors.orange).withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(isCompleted ? Icons.check_circle : Icons.pending,
              color: isCompleted ? Colors.green : Colors.orange),
          const SizedBox(width: 12),
          Text(
            isCompleted ? "Đơn hàng đã hoàn thành" : "Đơn hàng đang chờ xử lý",
            style: TextStyle(
              color:
                  isCompleted ? Colors.green.shade700 : Colors.orange.shade700,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Hàm danh sách sản phẩm
  Widget _buildProductList(NumberFormat format) {
    // Trường hợp đơn hàng không có sản phẩm nào
    if (order.items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Text("Không có chi tiết sản phẩm",
            textAlign: TextAlign.center),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: order.items.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final item = order.items[index]; // Lấy từng sản phẩm từ list
          return ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            title: Text(
              item.productName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            subtitle: Text(
              "Số lượng: ${item.quantity}",
              style: const TextStyle(color: Colors.grey),
            ),
            trailing: Text(
              "${format.format(item.price * item.quantity)}đ", // Tính tổng tiền món đó
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.blueAccent),
            ),
          );
        },
      ),
    );
  }
}
