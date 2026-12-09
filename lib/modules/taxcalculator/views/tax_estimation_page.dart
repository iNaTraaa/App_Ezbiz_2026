import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/taxcalculator/controllers/predict_tax_controller.dart';
import 'package:ezbiz/modules/taxcalculator/models/predict_tax_model.dart';

class TaxEstimationPage extends StatefulWidget {
  const TaxEstimationPage({super.key});

  @override
  State<TaxEstimationPage> createState() => _TaxEstimationPageState();
}

class _TaxEstimationPageState extends State<TaxEstimationPage> {
  final PredictTaxController taxController = Get.put(PredictTaxController());

  final _currencyFormat =
      NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  // Cố định thuế suất theo quy định mới của bạn
  final double vatRate = 0.01; // Thuế GTGT: 1%
  final double pitRate = 0.005; // Thuế TNCN: 0.5%
  final double taxThreshold = 500000000; // Ngưỡng 500 triệu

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
        if (taxController.isLoading.value) {
          return _buildShimmerLoading();
        }

        final data = taxController.predictTax.value;
        if (data == null) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Không thể tải dữ liệu dự toán thuế..."),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => taxController.fetchTaxData(),
                  child: const Text("Thử lại"),
                ),
              ],
            ),
          );
        }

        // Lấy tổng doanh thu cả năm nay gộp từ cả 2 mô hình kinh doanh
        double yearlyRev = data.tongDoanhThuNamNay;

        // Cập nhật: Doanh thu dưới 500 triệu được miễn thuế
        bool isTaxExempt = yearlyRev < taxThreshold;

        return RefreshIndicator(
          onRefresh: () => taxController.fetchTaxData(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // thẻ thông tin mô hình kinh doanh
                _buildBusinessModelInfo(),
                const SizedBox(height: 20),

                // Chi tiết doanh thu năm nay gộp các mô hình
                _buildRevenueDetailsCard(data),
                const SizedBox(height: 20),

                // thanh tiến trình doanh thu (Cập nhật mốc 500tr)
                _buildYearlyProgressCard(yearlyRev, isTaxExempt),
                const SizedBox(height: 20),

                // Tổng thuế dự kiến
                if (!isTaxExempt)
                  _buildYearlyTaxCard(yearlyRev)
                else
                  _buildExemptMessageCard(),

                const SizedBox(height: 20),

                // Dòng lưu ý mới thêm vào
                _buildImportantNote(),

                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      }),
    );
  }

  // Thẻ thông tin Mô hình Tạp hóa (Cập nhật text thuế suất)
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
                Text("Mô hình: Hộ Kinh Doanh",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFF3F51B5))),
                SizedBox(height: 4),
                Text(
                    "Thuế suất: 1% GTGT toàn bộ doanh thu\n& 0.5% TNCN trên phần vượt 500tr",
                    style: TextStyle(fontSize: 12, color: Colors.black87)),
              ],
            ),
          )
        ],
      ),
    );
  }

  // Card hiển thị mốc 500 triệu
  Widget _buildYearlyProgressCard(double yearlyRev, bool isTaxExempt) {
    double progress = (yearlyRev / taxThreshold).clamp(0.0, 1.0);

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
              const Text("500.000.000 ₫",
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
                : "Doanh thu đã vượt 500 triệu/năm. Bạn bắt đầu phải nộp thuế.",
            style: TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: isTaxExempt ? Colors.green[700] : Colors.red[700]),
          ),
        ],
      ),
    );
  }

  // Card tính tổng thuế theo công thức mới
  Widget _buildYearlyTaxCard(double yearlyRev) {
    // Thuế GTGT: Doanh thu * 1%
    double vatAmount = yearlyRev * vatRate;
    // Thuế TNCN: (Doanh thu - 500tr) * 0.5%
    double pitAmount = (yearlyRev - taxThreshold) * pitRate;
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
          _taxRowItem("Doanh thu năm:", yearlyRev, Colors.white),
          const SizedBox(height: 8),
          _taxRowItem("Thuế GTGT (1%):", vatAmount, Colors.white70),
          const SizedBox(height: 8),
          _taxRowItem("Thuế TNCN (0.5% phần vượt):", pitAmount, Colors.white70),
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

  // Card thông báo miễn thuế (Cập nhật mốc 500tr)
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
              "Năm nay bạn không cần nộp thuế do tổng doanh thu chưa vượt mức 500 triệu VNĐ.",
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

  // Widget hiển thị dòng lưu ý cuối trang
  Widget _buildImportantNote() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.0),
      child: Text(
        "Lưu ý: Kết quả trên áp dụng cho nghĩa vụ thuế kinh doanh cốt lõi. Số tiền chưa bao gồm nghĩa vụ bảo hiểm/thuế của người lao động và các loại thuế hàng hóa đặc thù nếu nhập khẩu trực tiếp",
        style: TextStyle(
          fontSize: 12,
          color: Colors.grey,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }

  // Widget hiển thị chi tiết doanh thu từng mô hình gộp lại
  Widget _buildRevenueDetailsCard(PredictTaxModel data) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Chi tiết doanh thu năm nay",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 15),
          _detailRowItem("Doanh thu Tạp hóa:", data.doanhThuShopNamNay),
          const SizedBox(height: 10),
          _detailRowItem("Doanh thu F&B:", data.doanhThuFnbNamNay),
          const Divider(height: 25, thickness: 1),
          _detailRowItem(
            "Tổng doanh thu năm:",
            data.tongDoanhThuNamNay,
            isTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _detailRowItem(String title, double amount, {bool isTotal = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: isTotal ? 14 : 13,
            fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            color: isTotal ? Colors.black : Colors.black87,
          ),
        ),
        Text(
          _currencyFormat.format(amount),
          style: TextStyle(
            fontSize: isTotal ? 15 : 13,
            fontWeight: FontWeight.bold,
            color: isTotal ? const Color(0xFF2211C2) : Colors.black87,
          ),
        ),
      ],
    );
  }

  // Widget khung xương giả lập tải dữ liệu hiệu ứng nhấp nháy
  Widget _buildShimmerLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Shimmer của Business model card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                const ShimmerPlaceholder(width: 36, height: 36, borderRadius: 18),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      ShimmerPlaceholder(width: 120, height: 14, borderRadius: 4),
                      SizedBox(height: 8),
                      ShimmerPlaceholder(width: 200, height: 12, borderRadius: 4),
                    ],
                  ),
                )
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Shimmer của Detail card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ShimmerPlaceholder(width: 180, height: 16, borderRadius: 4),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    ShimmerPlaceholder(width: 100, height: 13, borderRadius: 4),
                    ShimmerPlaceholder(width: 80, height: 13, borderRadius: 4),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    ShimmerPlaceholder(width: 80, height: 13, borderRadius: 4),
                    ShimmerPlaceholder(width: 70, height: 13, borderRadius: 4),
                  ],
                ),
                const Divider(height: 25, thickness: 1),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    ShimmerPlaceholder(width: 120, height: 14, borderRadius: 4),
                    ShimmerPlaceholder(width: 90, height: 14, borderRadius: 4),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Shimmer của Progress card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                ShimmerPlaceholder(width: 160, height: 16, borderRadius: 4),
                SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ShimmerPlaceholder(width: 100, height: 18, borderRadius: 4),
                    ShimmerPlaceholder(width: 90, height: 14, borderRadius: 4),
                  ],
                ),
                SizedBox(height: 12),
                ShimmerPlaceholder(width: double.infinity, height: 12, borderRadius: 6),
                SizedBox(height: 15),
                ShimmerPlaceholder(width: 250, height: 13, borderRadius: 4),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Shimmer của Tax card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ShimmerPlaceholder(width: 150, height: 13, borderRadius: 4),
                const SizedBox(height: 12),
                const ShimmerPlaceholder(width: 180, height: 28, borderRadius: 4),
                const SizedBox(height: 20),
                const Divider(height: 20),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    ShimmerPlaceholder(width: 110, height: 13, borderRadius: 4),
                    ShimmerPlaceholder(width: 90, height: 13, borderRadius: 4),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    ShimmerPlaceholder(width: 130, height: 13, borderRadius: 4),
                    ShimmerPlaceholder(width: 70, height: 13, borderRadius: 4),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Widget Shimmer hiệu ứng mờ nhấp nháy tùy biến dùng chung cho các màn hình loading
class ShimmerPlaceholder extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerPlaceholder({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<ShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
          ),
        );
      },
    );
  }
}
