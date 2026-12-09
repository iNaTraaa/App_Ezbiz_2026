import 'package:ezbiz/core/widgets/pdf_invoice_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/fnb_order_model.dart';
import '../controllers/fnb_order_history_controller.dart';

class FnbOrderDetailPage extends StatefulWidget {
  final FnbOrderModel order;

  const FnbOrderDetailPage({super.key, required this.order});

  @override
  State<FnbOrderDetailPage> createState() => _FnbOrderDetailPageState();
}

class _FnbOrderDetailPageState extends State<FnbOrderDetailPage> {
  final historyController = Get.find<FnbOrderHistoryController>();
  bool _isFetchingDetails = false;
  String _sellerId = "";

  @override
  void initState() {
    super.initState();
    _loadSellerId();
    _fetchFreshDetails();
  }

  Future<void> _loadSellerId() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _sellerId = prefs.getString("seller_id") ?? "";
    });
  }

  Future<void> _fetchFreshDetails() async {
    setState(() => _isFetchingDetails = true);
    try {
      await historyController.fetchOrders();
    } catch (e) {
      print("Lỗi khi tải lại danh sách đơn hàng: $e");
    } finally {
      if (mounted) {
        setState(() => _isFetchingDetails = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
    final currencyFormat = NumberFormat('#,###', 'vi_VN');

    return Scaffold(
      backgroundColor: const Color(0xFFF1F4F8),
      appBar: AppBar(
        title: Obx(() {
          final currentOrder = historyController.orders
                  .firstWhereOrNull((o) => o.id == widget.order.id) ??
              widget.order;
          return Text("Chi tiết ${currentOrder.orderCode}");
        }),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: Obx(() {
        final currentOrder = historyController.orders
                .firstWhereOrNull((o) => o.id == widget.order.id) ??
            widget.order;

        return Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Trạng thái đơn hàng
                  _buildStatusCard(currentOrder),
                  const SizedBox(height: 20),

                  // Thông tin chung
                  _buildSectionTitle("Thông tin chung"),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow("Mã hóa đơn", currentOrder.orderCode),
                        const Divider(height: 24),
                        _buildInfoRow("Bàn phục vụ", currentOrder.tableNo),
                        const Divider(height: 24),
                        _buildInfoRow(
                            "Khách hàng",
                            currentOrder.customerId.isNotEmpty
                                ? currentOrder.customerId
                                : "Khách vãng lai"),
                        const Divider(height: 24),
                        _buildInfoRow("Thời gian lập",
                            dateFormat.format(currentOrder.createdAt)),
                        // if (currentOrder.paymentMethod != null) ...[
                        //   const Divider(height: 24),
                        //   _buildInfoRow("Phương thức TT",
                        //       currentOrder.paymentMethod ?? ""),
                        // ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Danh sách các món ăn
                  _buildSectionTitle("Danh sách món ăn"),
                  _buildFoodList(currentOrder, currencyFormat),
                  const SizedBox(height: 20),

                  // Tổng tiền thanh toán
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
                          "${currencyFormat.format(currentOrder.totalAmount)}đ",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),

                  // Các tác vụ hành động quản lý đơn hàng
                  _buildManagementActions(context, currentOrder),

                  // Các tác vụ In & Chia sẻ hóa đơn PDF
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await PdfInvoiceService.createAndShareFnbOrder(
                                currentOrder);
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
                            await PdfInvoiceService.createAndShareFnbOrder(
                                currentOrder);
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
            if (_isFetchingDetails || historyController.isLoading.value)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  color: Color(0xFF2211C2),
                  backgroundColor: Colors.transparent,
                  minHeight: 2,
                ),
              ),
          ],
        );
      }),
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

  Widget _buildStatusCard(FnbOrderModel order) {
    bool isCompleted = order.status == 'completed';
    bool isCancelled = order.status == 'cancelled';

    Color color =
        isCompleted ? Colors.green : (isCancelled ? Colors.red : Colors.orange);

    String label = isCompleted
        ? "Đơn hàng đã thanh toán"
        : (isCancelled ? "Đơn hàng đã bị hủy" : "Đơn hàng đang chờ thanh toán");

    IconData icon = isCompleted
        ? Icons.check_circle
        : (isCancelled ? Icons.cancel : Icons.pending);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: color.withAlpha(200),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodList(FnbOrderModel currentOrder, NumberFormat format) {
    if (currentOrder.items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Text("Không có chi tiết món ăn", textAlign: TextAlign.center),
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
        itemCount: currentOrder.items.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final item = currentOrder.items[index];
          return ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            title: Text(
              item.foodItemName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Số lượng: ${item.quantity}", style: const TextStyle(color: Colors.grey)),
                if (item.note.isNotEmpty)
                  Text("Ghi chú: ${item.note}", style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
              ],
            ),
            trailing: Text(
              "${format.format(item.price * item.quantity)}đ",
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.blueAccent),
            ),
          );
        },
      ),
    );
  }

  Widget _buildManagementActions(BuildContext context, FnbOrderModel currentOrder) {
    if (currentOrder.status == 'pending_confirmation') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "TÁC VỤ QUẢN LÝ ĐƠN HÀNG",
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          _showConfirmDialog(
                            title: "Hủy đơn gọi món",
                            content:
                                "Bạn có chắc chắn muốn hủy đơn hàng ${currentOrder.orderCode} và giải phóng bàn?",
                            confirmColor: Colors.red,
                            onConfirm: () async {
                              await historyController.cancelOrder(currentOrder.id);
                            },
                          );
                        },
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text("Hủy Đơn"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          _showConfirmDialog(
                            title: "Xác nhận đã thu tiền",
                            content:
                                "Xác nhận đơn hàng ${currentOrder.orderCode} đã thanh toán đủ bằng tiền mặt và giải phóng bàn?",
                            confirmColor: Colors.green,
                            onConfirm: () async {
                              await historyController.markOrderAsPaid(currentOrder.id);
                            },
                          );
                        },
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: const Text("Đã Thu Tiền"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
        ],
      );
    }
    return const SizedBox.shrink();
  }

  void _showConfirmDialog({
    required String title,
    required String content,
    required Color confirmColor,
    required VoidCallback onConfirm,
  }) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text("Quay lại", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: confirmColor),
            onPressed: () {
              Get.back();
              onConfirm();
            },
            child: const Text("Xác nhận", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
