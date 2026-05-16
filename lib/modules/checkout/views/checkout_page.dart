import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/checkout/views/paymemt_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/intl.dart';
import 'package:audioplayers/audioplayers.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage>
    with SingleTickerProviderStateMixin {
  final Color primaryColor = const Color(0xFF2211C2);
  final List<CartItem> _cartItems = [];
  bool _isScanning = true;
  final AudioPlayer _audioPlayer = AudioPlayer();
  late AnimationController _animationController;
  Product? _suggestedProduct;

  double get _totalAmount =>
      _cartItems.fold(0, (sum, item) => sum + item.total);

  @override
  void initState() {
    super.initState();
    // Cấu hình âm thanh
    AudioCache.instance.prefix = '';

    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
  }

  void _playBeep() async {
    try {
      await _audioPlayer.play(AssetSource('lib/assets/sounds/beep.mp3'));
    } catch (e) {
      print("Lỗi âm thanh: $e");
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _animationController.dispose();
    super.dispose();
  }

  // --- HỘP THOẠI NHẬP SỐ LƯỢNG THỦ CÔNG ---
  void _showManualQuantityDialog(CartItem item) {
    final TextEditingController quantityController =
        TextEditingController(text: item.quantity.toString());

    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Nhập số lượng",
            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("Sản phẩm: ${item.product.name}",
                style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 15),
            TextField(
              controller: quantityController,
              keyboardType: TextInputType.number,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                hintText: "0",
                helperText: "Tồn kho tối đa: ${item.product.stock}",
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text("Hủy")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              int? newQty = int.tryParse(quantityController.text);
              if (newQty != null && newQty > 0) {
                if (newQty <= item.product.stock) {
                  setState(() => item.quantity = newQty);
                  Get.back();
                } else {
                  Get.snackbar("Lỗi", "Số lượng vượt quá tồn kho!",
                      backgroundColor: Colors.redAccent,
                      colorText: Colors.white);
                }
              }
            },
            child:
                const Text("Xác nhận", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- DIALOG BÁO LỖI SKU ---
  void _showErrorDialog(String sku) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 30),
            SizedBox(width: 10),
            Text("Không tìm thấy mã",
                style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
            "Mã SKU: $sku không tồn tại trong hệ thống. Vui lòng kiểm tra lại."),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Get.back();
                setState(() => _isScanning = true);
              },
              child: const Text("Tiếp tục quét",
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      barrierDismissible: false,
    );
  }

  void _onDetect(BarcodeCapture capture) async {
    if (!_isScanning) return;
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
      final String sku = barcodes.first.rawValue!.trim();
      setState(() => _isScanning = false);

      Product? product = await ProductController().getProductBySKU(sku);

      if (product != null) {
        if (_addToCart(product)) {
          _playBeep();
          _checkRecommendation(product); // Kiểm tra gợi ý
          await Future.delayed(const Duration(milliseconds: 1500));
          if (mounted) setState(() => _isScanning = true);
        }
      } else {
        _showErrorDialog(sku);
      }
    }
  }

  bool _addToCart(Product product) {
    int index = _cartItems.indexWhere((item) => item.product.id == product.id);
    if (index != -1) {
      if (_cartItems[index].quantity < product.stock) {
        setState(() => _cartItems[index].quantity++);
        return true;
      } else {
        Get.snackbar("Giới hạn", "Vượt quá tồn kho (${product.stock})",
            backgroundColor: Colors.redAccent, colorText: Colors.white);
        return false;
      }
    } else {
      if (product.stock > 0) {
        setState(() => _cartItems.add(CartItem(product: product)));
        return true;
      } else {
        Get.snackbar("Hết hàng", "Sản phẩm đã hết hàng.",
            backgroundColor: Colors.redAccent, colorText: Colors.white);
        return false;
      }
    }
  }

  // --- LOGIC GỢI Ý MUA KÈM (LẤY DỮ LIỆU THẬT TỪ KHO) ---
  Future<void> _checkRecommendation(Product pickedProduct) async {
    String name = pickedProduct.name.toLowerCase();
    String? suggestedSku;

    // Rule Mock: Định nghĩa cặp sản phẩm dựa trên SKU thực tế trong kho của bạn
    if (name.contains("hảo hảo")) {
      suggestedSku = "100006"; // Thay bằng mã SKU thực tế của Xúc xích trong kho bạn
    } else if (name.contains("bia")) {
      suggestedSku = "100038"; // Thay bằng mã SKU thực tế của Hạt hướng dương
    }

    if (suggestedSku != null) {
      // Truy vấn sản phẩm thật từ Database
      Product? realProduct = await ProductController().getProductBySKU(suggestedSku);

      if (realProduct != null) {
        // Kiểm tra nếu sản phẩm này chưa có trong giỏ hàng
        bool isAlreadyInCart = _cartItems.any((item) => item.product.id == realProduct.id);
        if (!isAlreadyInCart) {
          setState(() => _suggestedProduct = realProduct);
          return;
        }
      }
    }
    
    // Nếu không tìm thấy hoặc đã có trong giỏ thì ẩn gợi ý
    if (mounted) setState(() => _suggestedProduct = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: const Text("Máy Quét Bán Hàng",
            style: TextStyle(
                fontWeight: FontWeight.w800,
                color: Colors.black,
                fontSize: 18)),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.black),
            onPressed: () => Get.back()),
      ),
      body: Column(
        children: [
          // SCANNER AREA
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Container(
                  height: 180,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        MobileScanner(onDetect: _onDetect),
                        _buildScannerOverlay(),
                        if (!_isScanning)
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: const BoxDecoration(
                                  color: Colors.green, shape: BoxShape.circle),
                              child: const Icon(Icons.check,
                                  color: Colors.white, size: 35),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Wiget gợi ý 
                if (_suggestedProduct != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.auto_awesome,
                              color: Colors.orange, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Khách thường mua cùng:",
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.orange,
                                        fontWeight: FontWeight.bold)),
                                Text(_suggestedProduct!.name,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              _addToCart(_suggestedProduct!);
                              setState(() => _suggestedProduct = null);
                            },
                            style: TextButton.styleFrom(
                                backgroundColor: Colors.orange,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10))),
                            child: const Text("THÊM",
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold)),
                          ),
                          IconButton(
                            onPressed: () =>
                                setState(() => _suggestedProduct = null),
                            icon: const Icon(Icons.close,
                                size: 18, color: Colors.grey),
                          )
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Giỏ hàng
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: _cartItems.isEmpty
                  ? const Center(
                      child: Text("Đang chờ quét mã...",
                          style: TextStyle(color: Colors.grey)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 25, 20, 20),
                      itemCount: _cartItems.length,
                      itemBuilder: (context, index) {
                        final item = _cartItems[index];
                        return Dismissible(
                          key: Key(item.product.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(20)),
                            child: const Icon(Icons.delete_sweep,
                                color: Colors.white, size: 28),
                          ),
                          onDismissed: (direction) =>
                              setState(() => _cartItems.removeAt(index)),
                          child: _buildCartCard(item),
                        );
                      },
                    ),
            ),
          ),

          // Footer
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildScannerOverlay() {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return CustomPaint(
          size: Size.infinite,
          painter: ScannerOverlayPainter(
              scanPos: _animationController.value, isScanning: _isScanning),
        );
      },
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      color: Colors.white,
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("TỔNG CỘNG",
                  style: TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                      fontWeight: FontWeight.bold)),
              Text(
                  NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                      .format(_totalAmount),
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: primaryColor)),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed: _cartItems.isEmpty
                    ? null
                    : () => Get.to(() => PaymentPage(cartItems: _cartItems)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: const Text("THANH TOÁN",
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartCard(CartItem item) {
    bool isAtMax = item.quantity >= item.product.stock;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: DisplayImage(
                  imageUrl: item.product.imageUrl, width: 55, height: 55)),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.product.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15)),
                Text("Tồn: ${item.product.stock} | SKU: ${item.product.sku}",
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
                const SizedBox(height: 4),
                Text(
                    NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                        .format(item.product.price),
                    style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
              ],
            ),
          ),
          // BỘ ĐIỀU CHỈNH
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                IconButton(
                    onPressed: item.quantity <= 1
                        ? null
                        : () => setState(() => item.quantity--),
                    icon: const Icon(Icons.remove, size: 18),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(8)),
                InkWell(
                  onTap: () => _showManualQuantityDialog(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text("${item.quantity}",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        )),
                  ),
                ),
                IconButton(
                    onPressed:
                        isAtMax ? null : () => setState(() => item.quantity++),
                    icon: Icon(Icons.add,
                        size: 18, color: isAtMax ? Colors.grey : primaryColor),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(8)),
              ],
            ),
          )
        ],
      ),
    );
  }
}

class ScannerOverlayPainter extends CustomPainter {
  final double scanPos;
  final bool isScanning;

  ScannerOverlayPainter({required this.scanPos, required this.isScanning});

  @override
  void paint(Canvas canvas, Size size) {
    final paintMask = Paint()..color = Colors.black54;
    final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(size.width / 2, size.height / 2),
            width: 220,
            height: 120),
        const Radius.circular(20));
    canvas.drawPath(
        Path.combine(PathOperation.difference, Path()..addRect(Rect.largest),
            Path()..addRRect(rrect)),
        paintMask);

    final borderPaint = Paint()
      ..color = isScanning ? const Color(0xFF2211C2) : Colors.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    double cs = 25;
    final cp = Path();
    cp.moveTo(rrect.left, rrect.top + cs);
    cp.lineTo(rrect.left, rrect.top);
    cp.lineTo(rrect.left + cs, rrect.top);
    cp.moveTo(rrect.right - cs, rrect.top);
    cp.lineTo(rrect.right, rrect.top);
    cp.lineTo(rrect.right, rrect.top + cs);
    cp.moveTo(rrect.right, rrect.bottom - cs);
    cp.lineTo(rrect.right, rrect.bottom);
    cp.lineTo(rrect.right - cs, rrect.bottom);
    cp.moveTo(rrect.left + cs, rrect.bottom);
    cp.lineTo(rrect.left, rrect.bottom);
    cp.lineTo(rrect.left, rrect.bottom - cs);
    canvas.drawPath(cp, borderPaint);

    if (isScanning) {
      final sweepPaint = Paint()
        ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              const Color(0xFF2211C2).withOpacity(0.3),
              Colors.transparent
            ]).createShader(Rect.fromLTWH(
            rrect.left, rrect.top + (scanPos * 100), rrect.width, 20));
      canvas.drawRect(
          Rect.fromLTWH(
              rrect.left, rrect.top + (scanPos * 100), rrect.width, 20),
          sweepPaint);
    }
  }

  @override
  bool shouldRepaint(ScannerOverlayPainter oldDelegate) => true;
}
