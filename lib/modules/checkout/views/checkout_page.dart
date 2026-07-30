import 'package:cloud_firestore/cloud_firestore.dart';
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
import 'package:ezbiz/modules/checkout/controllers/payment_queue_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/profile/controllers/user_controller.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';

// Danh sách sản phẩm import từ bên ngoài (KHDL 2026)
const Map<String, String> _productNameToSku = {
  "mì hảo hảo tôm chua cay": "100001",
  "mì kokomi 90g": "100002",
  "mì omachi xốt bò hầm": "100003",
  "mì 3 miền tôm chua cay": "100004",
  "phở đệ nhất vina acecook": "100005",
  "xúc xích tiệt trùng vissan (cây lẻ)": "100006",
  "xúc xích tiệt trùng vissan": "100006",
  "cá nục sốt cà 3 cô gái": "100007",
  "trứng gà ta": "100008",
  "gạo st25 túi 5kg": "100009",
  "nước mắm nam ngư 750ml": "100010",
  "hạt nêm knorr 400g": "100011",
  "bột ngọt ajinomoto 454g": "100012",
  "dầu ăn tường an 1l": "100013",
  "tương ớt chinsu 250g": "100014",
  "nước tương tam thái tử 500ml": "100015",
  "đường cát trắng túi 1kg": "100016",
  "muối tôm tây ninh loại 1": "100017",
  "bột canh hải châu 190g": "100018",
  "nước suối aquafina 500ml": "100019",
  "nước tăng lực sting dâu": "100020",
  "bò húc (redbull) lon": "100021",
  "bò húc redbull lon": "100021",
  "coca-cola lon 320ml": "100022",
  "trà xanh không độ": "100023",
  "bia tiger lon": "100024",
  "bia saigon special": "100025",
  "sữa tươi vinamilk có đường 180ml": "100026",
  "sữa tươi th true milk ít đường 180ml": "100027",
  "sữa milo lúa mạch 180ml": "100028",
  "sữa đậu nành fami nguyên chất": "100029",
  "sữa đặc ông thọ đỏ lon": "100030",
  "sữa chua vinamilk trắng": "100031",
  "bánh chocopie hộp 6 cái": "100032",
  "bánh quy cosy marie 136g": "100033",
  "snack oishi tôm cay": "100034",
  "bánh oreo socola": "100035",
  "kẹo cool air vỉ 10 viên": "100036",
  "kẹo mút chupa chups": "100037",
  "hạt hướng dương chacheer": "100038",
  "dầu gội clear gói lẻ": "100039",
  "xà bông cục lifebuoy": "100040",
  "kem đánh răng p/s trà xanh 190g": "100041",
  "kem đánh răng p-s trà xanh 190g": "100041",
  "bàn chải colgate": "100042",
  "băng vệ sinh kotex siêu mỏng": "100043",
  "bột giặt omo 800g": "100044",
  "nước xả comfort gói lẻ": "100045",
  "nước rửa chén sunlight chanh 400g": "100046",
  "giấy vệ sinh hà nội 10 cuộn": "100047",
  "khăn ướt bobby 80 tờ": "100048",
  "bật lửa (quẹt gas)": "100049",
  "pin con thỏ aa": "100050",
};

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

  // Diaglog nhập số lượng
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

  // Dialog báo lỗi mã SKU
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

  // Xử lý quét mã barcode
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

  // Thêm sản phẩm vào giỏ hàng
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

  //Logic gợi ý thêm sản phẩm mua kèm
  Future<void> _checkRecommendation(Product pickedProduct) async {
    print("====== DEBUG RECOMMENDATION ======");
    print("Sản phẩm vừa quét: '${pickedProduct.name}'");
    try {
      // Chuẩn hóa tên sản phẩm vừa quét để làm Document ID trên Firestore.
      String docId = pickedProduct.name.replaceAll("/", "-");
      print("Document ID truy vấn Firestore: '$docId'");

      // Truy vấn tài liệu gợi ý từ collection 'product_recommendations'
      final docSnapshot = await FirebaseFirestore.instance
          .collection('product_recommendations')
          .doc(docId)
          .get();

      print("Tài liệu Firestore tồn tại? ${docSnapshot.exists}");
      if (docSnapshot.exists) {
        final data = docSnapshot.data();
        print("Dữ liệu raw từ Firestore: $data");
        if (data != null && data['items'] != null) {
          final items = data['items'];
          print("Trường 'items': $items (Kiểu dữ liệu: ${items.runtimeType})");
          List<dynamic> recommendations = [];

          if (items is List) {
            recommendations = items;
          } else if (items is Map) {
            // Sắp xếp các khóa số để lấy danh sách gợi ý theo thứ tự ưu tiên
            final sortedKeys = items.keys
                .where((k) => int.tryParse(k.toString()) != null)
                .toList()
              ..sort((a, b) =>
                  int.parse(a.toString()).compareTo(int.parse(b.toString())));
            print("Khóa số được sắp xếp trong items Map: $sortedKeys");
            for (var key in sortedKeys) {
              recommendations.add(items[key]);
            }
          }

          print("Danh sách gợi ý đã phân tích: $recommendations");

          // Duyệt qua danh sách gợi ý để tìm sản phẩm phù hợp đầu tiên
          for (var item in recommendations) {
            if (item is Map) {
              final suggestedName = item['suggested_product'] as String?;
              print("  -> Kiểm tra sản phẩm gợi ý: '$suggestedName'");
              if (suggestedName != null) {
                // Ánh xạ tên sản phẩm sang SKU tương ứng
                final normalizedKey = suggestedName.toLowerCase().trim();
                final sku = _productNameToSku[normalizedKey];
                print("    - Tên chuẩn hóa: '$normalizedKey'");
                print("    - Mã SKU tương ứng trong _productNameToSku: '$sku'");
                if (sku != null) {
                  // Lấy thông tin sản phẩm thật từ kho hàng (inventory)
                  Product? realProduct =
                      await ProductController().getProductBySKU(sku);
                  print(
                      "    - Sản phẩm trong Database: ${realProduct != null ? realProduct.name : 'KHÔNG TÌM THẤY'}");
                  if (realProduct != null) {
                    // Kiểm tra xem sản phẩm gợi ý này đã có trong giỏ hàng chưa
                    bool isAlreadyInCart =
                        _cartItems.any((item) => item.product.sku == sku);
                    print("    - Đã có trong giỏ hàng? $isAlreadyInCart");
                    if (!isAlreadyInCart) {
                      print("    => CHẤP NHẬN GỢI Ý: ${realProduct.name}");
                      if (mounted) {
                        setState(() => _suggestedProduct = realProduct);
                      }
                      return; // Hiển thị sản phẩm đầu tiên hợp lệ và kết thúc
                    }
                  }
                } else {
                  print(
                      "    [CẢNH BÁO] Không tìm thấy SKU cho tên gợi ý này trong bảng static!");
                }
              }
            }
          }
        } else {
          print("Trường 'items' bị null hoặc không tồn tại trong tài liệu.");
        }
      } else {
        print(
            "Không tồn tại document ID '$docId' trong collection 'product_recommendations'.");
      }
    } catch (e) {
      print("Lỗi khi tải gợi ý từ Firestore: $e");
    }

    // Nếu không tìm thấy gợi ý hợp lệ hoặc lỗi, ẩn phần gợi ý
    print("=> Không tìm thấy gợi ý hợp lệ, ẩn gợi ý.");
    if (mounted) {
      setState(() => _suggestedProduct = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    print("====== CHECKOUT PAGE ======"); 
    print("BUILD: _suggestedProduct = ${_suggestedProduct?.name}");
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
        actions: [
          // Widget hiển thị số lượng đơn hàng đang chờ thanh toán chạy nền
          Obx(() {
            final queue = PaymentQueueController.to.pendingOrders;
            if (queue.isEmpty) return const SizedBox();

            return Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.hourglass_bottom_rounded,
                        color: Colors.orange, size: 26),
                    onPressed: () => _showPendingOrdersBottomSheet(context),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                          color: Colors.red, shape: BoxShape.circle),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        "${queue.length}",
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
      body: Column(
        children: [
          // Khu vực quét mã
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
                    : () => Get.to(() => PaymentPage(
                          cartItems:
                              List.from(_cartItems), // Truyền bản sao của list
                          onNewOrder: () {
                            setState(() {
                              _cartItems
                                  .clear(); // Xóa sạch giỏ hàng cũ để bắt đầu đơn mới
                              _suggestedProduct = null; // Ẩn gợi ý sản phẩm
                              _isScanning = true; // Tiếp tục mở camera quét
                            });
                          },
                        )),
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

  // Hàm hiển thị danh sách các đơn hàng đang chờ thanh toán chạy nền dưới dạng BottomSheet
  void _showPendingOrdersBottomSheet(BuildContext context) {
    Get.bottomSheet(
      Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.6, 
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Đơn Hàng Chờ Thanh Toán",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Get.back(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Flexible(
              child: Obx(() {
                final orders = PaymentQueueController.to.pendingOrders;
                if (orders.isEmpty) {
                  return const SizedBox(
                    height: 150,
                    child: Center(
                      child: Text(
                        "Không có đơn hàng nào đang chờ.",
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 1,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        title: Text(
                          "Đơn hàng: ${order.orderCode}",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            "Số tiền: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(order.totalAmount)}\nThời gian: ${DateFormat('HH:mm dd/MM').format(order.createdAt)}",
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Nút xem lại mã QR để khách quét
                            IconButton(
                              icon: const Icon(Icons.qr_code_2,
                                  color: Colors.blue),
                              onPressed: () {
                                _showQRDialog(order);
                              },
                            ),
                            // Nút hủy đơn hàng đang chờ
                            IconButton(
                              icon: const Icon(Icons.cancel_outlined,
                                  color: Colors.red),
                              onPressed: () {
                                _showCancelConfirmDialog(order);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  // Hộp thoại hiển thị mã QR VietQR của đơn hàng để khách hàng quét lại
  void _showQRDialog(OrderModel order) {
    String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || order.id == null) return;

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('orders')
              .doc(order.id)
              .snapshots(),
          builder: (context, orderSnapshot) {
            if (orderSnapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (orderSnapshot.hasError ||
                !orderSnapshot.hasData ||
                !orderSnapshot.data!.exists) {
              return const Padding(
                padding: EdgeInsets.all(20.0),
                child: Text("Đơn hàng không tồn tại hoặc đã bị hủy",
                    style: TextStyle(color: Colors.red)),
              );
            }

            final orderData = orderSnapshot.data!.data() as Map<String, dynamic>;
            final String status = orderData['status'] ?? '';

            if (status == 'completed') {
              // Hiển thị giao diện thanh toán thành công
              return AnimatedSize(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeInOut,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.green,
                          size: 56,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        "Thanh Toán Thành Công!",
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.green),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "Đơn hàng ${order.orderCode} đã nhận đủ tiền.",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.4),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          onPressed: () => Get.back(),
                          child: const Text(
                            "ĐÓNG",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            // Nếu chưa thanh toán thành công, hiển thị mã QR bình thường
            return FutureBuilder<UserModel?>(
              future: UserController().getUserInfo(uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                    height: 200,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError ||
                    !snapshot.hasData ||
                    snapshot.data == null) {
                  return const Padding(
                    padding: EdgeInsets.all(20.0),
                    child: Text("Không thể tải thông tin ngân hàng",
                        style: TextStyle(color: Colors.red)),
                  );
                }

                final user = snapshot.data!;
                String bankId = user.bankName ?? "MB";
                String url =
                    "https://img.vietqr.io/image/$bankId-${user.bankNo}-compact.png?amount=${order.totalAmount.toInt()}&addInfo=${order.orderCode}&accountName=${Uri.encodeComponent(user.bankOwner ?? "")}";

                return AnimatedSize(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeInOut,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Mã QR đơn ${order.orderCode}",
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => Get.back(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(url, height: 260, fit: BoxFit.contain),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          "Số tiền: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(order.totalAmount)}",
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Nội dung chuyển khoản: ${order.orderCode}",
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  // Xác nhận hủy đơn hàng đang chờ
  void _showCancelConfirmDialog(OrderModel order) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Xác nhận hủy đơn",
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
            "Bạn có chắc chắn muốn hủy đơn hàng ${order.orderCode} và xóa khỏi hàng đợi không?"),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text("Không"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Get.back(); // Đóng dialog xác nhận
              PaymentQueueController.to
                  .cancelOrder(order.id!); // Gọi hàm hủy trong controller
            },
            child: const Text("Hủy Đơn", style: TextStyle(color: Colors.white)),
          ),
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
