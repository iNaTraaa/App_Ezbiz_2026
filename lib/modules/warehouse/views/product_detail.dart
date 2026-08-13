import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/views/edit_product.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

// Trang chi tiết sản phẩm - hiển thị đầy đủ thông tin sản phẩm
class ProductDetailPage extends StatefulWidget {
  // Sản phẩm cần hiển thị được truyền từ trang danh sách
  final Product product;

  const ProductDetailPage({super.key, required this.product});

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  // Sản phẩm hiện tại (có thể thay đổi sau khi chỉnh sửa)
  late Product _currentProduct;
  // Màu tím chủ đạo
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  void initState() {
    super.initState();
    // Gán sản phẩm ban đầu từ widget
    _currentProduct = widget.product;
    _refreshProductDetails();
  }

  Future<void> _refreshProductDetails() async {
    final freshProduct =
        await Get.find<ProductController>().getProductById(_currentProduct.id);
    if (freshProduct != null && mounted) {
      setState(() {
        _currentProduct = freshProduct;
      });
    }
  }

  // Hàm định dạng tiền tệ VNĐ
  String _formatCurrency(double amount) {
    return NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(amount);
  }

  // Hàm chuyển đến trang chỉnh sửa và cập nhật dữ liệu khi quay về
  void _onEditProduct() async {
    // Chuyển sang trang chỉnh sửa và chờ kết quả trả về
    final result =
        await Get.to(() => EditProductPage(product: _currentProduct));

    // Nếu có dữ liệu sản phẩm mới trả về, cập nhật lại giao diện
    if (result != null && result is Product) {
      setState(() {
        _currentProduct = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Chi tiết sản phẩm",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.black, size: 20),
          onPressed: () => Get.back(),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.edit_outlined, color: primaryColor),
            onPressed: _onEditProduct,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- PHẦN 1: HÌNH ẢNH SẢN PHẨM ---
            Container(
              width: double.infinity,
              height: 300,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(40),
                  bottomRight: Radius.circular(40),
                ),
              ),
              child: Center(
                child: Hero(
                  tag: _currentProduct.id,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: DisplayImage(
                        imageUrl: _currentProduct.imageUrl,
                        width: 250,
                        height: 250,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nhãn Phân loại
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _currentProduct.category,
                      style: TextStyle(
                          color: primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Tên sản phẩm & Giá
                  Text(
                    _currentProduct.name,
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatCurrency(_currentProduct.price),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent[700]),
                  ),

                  const SizedBox(height: 25),
                  const Divider(color: Colors.black12),
                  const SizedBox(height: 25),

                  // --- PHẦN 2: THÔNG SỐ CHI TIẾT (SKU, TỒN KHO, NHÀ CUNG CẤP) ---
                  Row(
                    children: [
                      _buildInfoTile(
                          Icons.qr_code_scanner,
                          "Mã SKU",
                          _currentProduct.sku.isNotEmpty
                              ? _currentProduct.sku
                              : "N/A"),
                      _buildInfoTile(Icons.inventory_2_outlined, "Tồn kho",
                          "${_currentProduct.stock}"),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildFullWidthInfoTile(Icons.storefront_outlined,
                      "Nhà cung cấp", _currentProduct.provider),

                  const SizedBox(height: 35),

                  // --- PHẦN 3: MÔ TẢ ---
                  const Text(
                    "Mô tả sản phẩm",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 10)
                      ],
                    ),
                    child: Text(
                      _currentProduct.description.isEmpty
                          ? "Sản phẩm này hiện chưa có mô tả chi tiết từ nhà quản lý."
                          : _currentProduct.description,
                      style: TextStyle(
                          fontSize: 15, color: Colors.grey[800], height: 1.6),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Widget hiển thị ô thông tin (Chia đôi màn hình)
  Widget _buildInfoTile(IconData icon, String label, String value) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.black.withOpacity(0.03)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: primaryColor, size: 24),
            const SizedBox(height: 10),
            Text(label,
                style: TextStyle(color: Colors.grey[600], fontSize: 12)),
            const SizedBox(height: 4),
            Text(value,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ],
        ),
      ),
    );
  }

  // Widget hiển thị ô thông tin (Toàn chiều rộng)
  Widget _buildFullWidthInfoTile(IconData icon, String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withOpacity(0.03)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: primaryColor, size: 22),
          ),
          const SizedBox(width: 15),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              const SizedBox(height: 2),
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
        ],
      ),
    );
  }
}
