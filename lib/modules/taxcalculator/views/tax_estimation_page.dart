import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class TaxEstimationPage extends StatefulWidget {
  const TaxEstimationPage({super.key});

  @override
  State<TaxEstimationPage> createState() => _TaxEstimationPageState();
}

class _TaxEstimationPageState extends State<TaxEstimationPage> {
  final OrderHistoryController orderController =
      Get.find<OrderHistoryController>();

  // Bỏ số 0 thập phân ở cuối cho gọn gàng
  final _currencyFormat =
      NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  // Cố định thuế suất cho mô hình Tiệm Tạp Hóa (Phân phối hàng hóa)
  final double vatRate = 0.01; // Thuế GTGT: 1%
  final double pitRate = 0.005; // Thuế TNCN: 0.5%

  // --- LOGIC TÍNH TOÁN DOANH THU NĂM ---
  double get _yearlyRevenue {
    DateTime now = DateTime.now();
    return orderController.orders
        .where((o) => o.status == 'completed' && o.createdAt.year == now.year)
        .fold(0.0, (sum, item) => sum + item.totalAmount);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        title: const Text("Dự toán Thuế kinh doanh ",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.black, size: 20),
          onPressed: () => Get.back(),
        ),
      ),
      body: Obx(() {
        if (orderController.orders.isEmpty) {
          return const Center(child: Text("Chưa có dữ liệu đơn hàng..."));
        }

        // Lấy doanh thu cả năm nay
        double yearlyRev = _yearlyRevenue;

        // Theo luật: Doanh thu năm <= 100 triệu thì miễn thuế
        bool isTaxExempt = yearlyRev <= 100000000;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // thẻ thông tin mô hình kinh doanh
              _buildBusinessModelInfo(),
              const SizedBox(height: 20),

              // thanh tiến trình doanh thu
              _buildYearlyProgressCard(yearlyRev, isTaxExempt),
              const SizedBox(height: 20),

              // Tổng thuế dự kiến
              if (!isTaxExempt)
                _buildYearlyTaxCard(yearlyRev)
              else
                _buildExemptMessageCard(),

              const SizedBox(height: 20),

              // // LỆ PHÍ MÔN BÀI
              // _buildLicenseFeeCard(yearlyRev),
              // const SizedBox(height: 40),
            ],
          ),
        );
      }),
    );
  }

  // Thẻ thông tin Mô hình Tạp hóa
  Widget _buildBusinessModelInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE8EAF6),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFC5CAE9)),
      ),
      child: Row(
        children: [
          const Icon(Icons.storefront, color: Color(0xFF3F51B5), size: 36),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text("Mô hình: Tiệm Tạp Hóa",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFF3F51B5))),
                SizedBox(height: 4),
                Text(
                    "Thuế suất áp dụng: 1.5% trên doanh thu\n(Bao gồm 1% GTGT & 0.5% TNCN)",
                    style: TextStyle(fontSize: 12, color: Colors.black87)),
              ],
            ),
          )
        ],
      ),
    );
  }

  // Card hiển thị mốc 100 triệu
  Widget _buildYearlyProgressCard(double yearlyRev, bool isTaxExempt) {
    double progress = (yearlyRev / 100000000).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Cột mốc tính thuế năm nay",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_currencyFormat.format(yearlyRev),
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isTaxExempt ? Colors.green : Colors.red)),
              const Text("100.000.000 ₫",
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 12,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(
                  isTaxExempt ? Colors.greenAccent.shade700 : Colors.redAccent),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isTaxExempt
                ? " Chúc mừng! Bạn đang trong mốc được Miễn Thuế GTGT và TNCN."
                : "Doanh thu đã vượt 100 triệu/năm. Bạn bắt đầu phải nộp thuế.",
            style: TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: isTaxExempt ? Colors.green[700] : Colors.red[700]),
          ),
        ],
      ),
    );
  }

  // Card tính tổng thuế theo năm
  Widget _buildYearlyTaxCard(double yearlyRev) {
    double vatAmount = yearlyRev * vatRate;
    double pitAmount = yearlyRev * pitRate;
    double totalTax = vatAmount + pitAmount;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2211C2), Color(0xFF4A3AFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF2211C2).withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Tổng Thuế Dự Kiến (Cả Năm)",
              style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          // Dùng FittedBox để số tiền thuế lớn không bị tràn dòng
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(_currencyFormat.format(totalTax),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900)),
          ),
          const SizedBox(height: 15),
          const Divider(color: Colors.white30),
          const SizedBox(height: 10),
          _taxRowItem("Doanh thu tính thuế năm:", yearlyRev, Colors.white),
          const SizedBox(height: 8),
          _taxRowItem("Thuế GTGT (1%):", vatAmount, Colors.white70),
          const SizedBox(height: 8),
          _taxRowItem("Thuế TNCN (0.5%):", pitAmount, Colors.white70),
        ],
      ),
    );
  }

  Widget _taxRowItem(String title, double amount, Color textColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: TextStyle(color: textColor, fontSize: 13)),
        Text(_currencyFormat.format(amount),
            style: TextStyle(
                color: textColor, fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }

  // Card thông báo miễn thuế (Hiện khi chưa vượt 100tr)
  Widget _buildExemptMessageCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: const Row(
        children: [
          Icon(Icons.check_circle, color: Colors.green, size: 40),
          SizedBox(width: 15),
          Expanded(
            child: Text(
              "Năm nay bạn không cần nộp thuế do tổng doanh thu chưa vượt mức 100 triệu VNĐ.",
              style: TextStyle(
                  color: Colors.green,
                  fontSize: 13,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // Card Lệ phí môn bài
  Widget _buildLicenseFeeCard(double yearlyRev) {
    String feeText = "Miễn phí";
    Color feeColor = Colors.green;

    if (yearlyRev > 500000000) {
      feeText = "1.000.000 ₫ / năm";
      feeColor = Colors.red;
    } else if (yearlyRev > 300000000) {
      feeText = "500.000 ₫ / năm";
      feeColor = Colors.orange;
    } else if (yearlyRev > 100000000) {
      feeText = "300.000 ₫ / năm";
      feeColor = const Color(0xFF2211C2);
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: Colors.amber.shade100, shape: BoxShape.circle),
            child: Icon(Icons.account_balance_wallet,
                color: Colors.amber.shade800),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Dự kiến Lệ phí Môn bài",
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 4),
                Text(feeText,
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: feeColor)),
              ],
            ),
          )
        ],
      ),
    );
  }
}
