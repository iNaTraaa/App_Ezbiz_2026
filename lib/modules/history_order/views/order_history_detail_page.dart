import 'package:ezbiz/core/widgets/pdf_invoice_service.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class OrderDetailPage extends StatefulWidget {
  final OrderModel order;

  const OrderDetailPage({super.key, required this.order});

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  final historyController = Get.find<OrderHistoryController>();
  final orderController = Get.find<OrderController>();
  bool _isFetchingDetails = false;

  @override
  void initState() {
    super.initState();
    _fetchFreshDetails();
  }

  Future<void> _fetchFreshDetails() async {
    if (widget.order.id == null) return;
    setState(() => _isFetchingDetails = true);
    try {
      await orderController.getOrderById(widget.order.id!);
    } catch (e) {
      print("Lỗi khi tải chi tiết đơn hàng: $e");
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
          // Lắng nghe realtime từ controller để tự động cập nhật tiêu đề
          final currentOrder = historyController.orders
                  .firstWhereOrNull((o) => o.id == widget.order.id) ??
              widget.order;
          return Text("Chi tiết ${currentOrder.orderCode ?? 'Đơn hàng'}");
        }),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: Obx(() {
        // Lấy thông tin đơn hàng realtime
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
              // Thẻ hiển thị trạng thái đơn hàng
              _buildStatusCard(currentOrder),
              const SizedBox(height: 20),

              // Thông tin khách hàng & Thời gian lập đơn
              _buildSectionTitle("Thông tin chung"),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  children: [
                    _buildInfoRow(
                        "Mã đơn hàng", currentOrder.orderCode ?? "N/A"),
                    const Divider(height: 24),
                    _buildInfoRow("Khách hàng",
                        currentOrder.customerId ?? "Khách vãng lai"),
                    const Divider(height: 24),
                    _buildInfoRow("Thời gian lập",
                        dateFormat.format(currentOrder.createdAt)),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Danh sách các mặt hàng đã mua
              _buildSectionTitle("Danh sách sản phẩm"),
              _buildProductList(currentOrder, currencyFormat),
              const SizedBox(height: 20),

              // Tổng kết số tiền thanh toán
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

              // Các nút hành động quản lý đơn hàng
              _buildManagementActions(context, currentOrder, historyController),

              // Các tác vụ In & Chia sẻ hóa đơn PDF
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await PdfInvoiceService.createAndShareOrder(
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
                        await PdfInvoiceService.createAndShareOrder(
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
        if (_isFetchingDetails)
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

  // Thẻ trạng thái đơn hàng
  Widget _buildStatusCard(OrderModel order) {
    bool isCompleted = order.status == 'completed';
    bool isCancelled = order.status == 'cancelled';

    Color color =
        isCompleted ? Colors.green : (isCancelled ? Colors.red : Colors.orange);

    String label = isCompleted
        ? "Đơn hàng đã hoàn thành"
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

  // Hàm danh sách sản phẩm
  Widget _buildProductList(OrderModel currentOrder, NumberFormat format) {
    if (currentOrder.items.isEmpty) {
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
        itemCount: currentOrder.items.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final item = currentOrder.items[index];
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
              "${format.format(item.price * item.quantity)}đ",
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.blueAccent),
            ),
          );
        },
      ),
    );
  }

  // Khối giao diện các thao tác quản lý đơn hàng
  Widget _buildManagementActions(BuildContext context, OrderModel currentOrder,
      OrderHistoryController controller) {
    // Nếu đơn hàng đang chờ thanh toán -> Cho phép đổi trạng thái sang đã thanh toán hoặc hủy đơn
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
                            title: "Hủy đơn hàng",
                            content:
                                "Bạn có chắc chắn muốn hủy đơn hàng ${currentOrder.orderCode}?",
                            confirmColor: Colors.red,
                            onConfirm: () async {
                              await controller.cancelOrder(currentOrder.id!);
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
                            title: "Xác nhận thanh toán",
                            content:
                                "Xác nhận đơn hàng ${currentOrder.orderCode} đã nhận đủ tiền thanh toán?",
                            confirmColor: Colors.green,
                            onConfirm: () async {
                              await controller
                                  .markOrderAsPaid(currentOrder.id!);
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
          const SizedBox(
              height:
                  25), 
        ],
      );
    }
    return const SizedBox.shrink();
  }

  // Dialog xác nhận thực hiện tác vụ thay đổi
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
            child:
                const Text("Xác nhận", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
