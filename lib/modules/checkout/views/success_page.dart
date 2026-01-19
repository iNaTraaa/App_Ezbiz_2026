import 'package:ezbiz/core/widgets/pdf_invoice_service.dart';
import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:confetti/confetti.dart';
import 'dart:math';

// Trang thông báo thanh toán thành công
class SuccessPage extends StatefulWidget {
  // Khai báo biến order để nhận dữ liệu từ PaymentPage truyền sang
  final OrderModel? order;

  const SuccessPage({super.key, this.order});

  @override
  State<SuccessPage> createState() => _SuccessPageState();
}

class _SuccessPageState extends State<SuccessPage> {
  late ConfettiController _controller;

  @override
  void initState() {
    super.initState();
    // Khởi tạo và chạy hiệu ứng pháo hoa ngay khi vào trang
    _controller = ConfettiController(duration: const Duration(seconds: 3));
    _controller.play();
  }

  @override
  void dispose() {
    // Giải phóng bộ nhớ cho controller pháo hoa
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Ngăn khách quay lại trang thanh toán bằng nút Back
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // Nếu khách nhấn Back, đưa họ về thẳng trang chủ với hiệu ứng mờ dần
        Get.offAll(
          () => const MainPage(),
          transition: Transition.fade,
          duration: const Duration(milliseconds: 800),
        );
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            // Nội dung chính hiển thị giữa màn hình
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Icon check xanh lá cây tượng trưng cho thành công
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Colors.green,
                      size: 100,
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      "THANH TOÁN THÀNH CÔNG!",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2211C2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      "Cảm ơn bạn đã tin dùng EzBiz.\nĐơn hàng của bạn đã được thanh toán.",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                    const SizedBox(height: 48),

                    // Nút xuất hóa đơn
                    // Chỉ hiển thị nếu có dữ liệu đơn hàng hợp lệ
                    if (widget.order != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: OutlinedButton.icon(
                          onPressed: () {
                
                            final tempTrans = InventoryTransaction(
                              id: widget.order!.orderCode ?? "EZ",
                              productId: "ORDER",
                              productName:
                                  "Hóa đơn đơn hàng ${widget.order!.orderCode}",
                              type: "export",
                              quantity: 1,
                              priceAtTime: widget.order!.totalAmount,
                              totalValue: widget.order!.totalAmount,
                              timestamp: widget.order!.createdAt,
                              note: "Thanh toán thành công qua hệ thống EzBiz",
                              stockAfter: 0,
                            );

                            // Gọi hàm tạo và chia sẻ file PDF
                            PdfInvoiceService.createAndShareInvoice(tempTrans);
                          },
                          label: const Text(
                            "XUẤT HÓA ĐƠN BÁN HÀNG",
                            style: TextStyle(
                              color: Color(0xFF2211C2),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 55),
                            side: const BorderSide(
                                color: Color(0xFF2211C2), width: 1.5),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30)),
                          ),
                        ),
                      ),

                    // Nút quay về trang chủ
                    ElevatedButton(
                      onPressed: () {
                        Get.offAll(
                          () => const MainPage(),
                          transition: Transition.cupertino,
                          duration: const Duration(milliseconds: 800),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2211C2),
                        minimumSize: const Size(double.infinity, 55),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30)),
                      ),
                      child: const Text(
                        "QUAY VỀ TRANG CHỦ",
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Hiệu ứng pháo hoa bắn từ trên đỉnh màn hình xuống
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _controller,
                blastDirection: pi / 2,
                maxBlastForce: 5,
                minBlastForce: 2,
                emissionFrequency: 0.05,
                numberOfParticles: 20,
                gravity: 0.1,
                colors: const [
                  Colors.green,
                  Colors.blue,
                  Colors.pink,
                  Colors.orange,
                  Colors.purple
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
