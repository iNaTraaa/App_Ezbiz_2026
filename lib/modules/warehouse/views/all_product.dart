import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/warehouse/views/add_product.dart';
import 'package:ezbiz/modules/warehouse/views/product_detail.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

// Trang tất cả sản phẩm - hiển thị toàn bộ kho hàng dạng lưới với thanh tìm kiếm
class AllProductsPage extends StatefulWidget {
  const AllProductsPage({super.key});

  @override
  State<AllProductsPage> createState() => _AllProductsPageState();
}

class _AllProductsPageState extends State<AllProductsPage> {
  // Chuỗi tìm kiếm hiện tại
  String searchQuery = "";
  // Controller điều khiển ô tìm kiếm
  final TextEditingController _searchController = TextEditingController();
  // Màu tím chủ đạo
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Kho Sản Phẩm",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.black, size: 20),
          onPressed: () => Get.back(),
        ),
        // Thanh tìm kiếm sản phẩm theo tên hoặc SKU
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _searchController,
              // Cập nhật kết quả lọc khi người dùng gõ
              onChanged: (value) =>
                  setState(() => searchQuery = value.toLowerCase()),
              decoration: InputDecoration(
                hintText: "Tìm tên sản phẩm, SKU...",
                prefixIcon: Icon(Icons.search, color: primaryColor),
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      // Nút thêm sản phẩm mới
      floatingActionButton: FloatingActionButton(
        backgroundColor: primaryColor,
        onPressed: () => Get.to(() => const AddProductPage()),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      // Lắng nghe realtime danh sách sản phẩm từ Firestore
      body: StreamBuilder<List<Product>>(
        stream: Get.find<ProductController>().products,
        builder: (context, snapshot) {
          // Hiển thị loading khi đang tải
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Color(0xFF2211C2)));
          }
          // Hiển thị trạng thái trống nếu chưa có sản phẩm
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return _buildEmptyState();
          }

          // Lọc sản phẩm theo tên hoặc mã SKU
          final products = snapshot.data!
              .where((p) =>
                  p.name.toLowerCase().contains(searchQuery) ||
                  p.sku.toLowerCase().contains(searchQuery))
              .toList();

          if (products.isEmpty) {
            return const Center(child: Text("Không tìm thấy sản phẩm phù hợp"));
          }

          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.72, // Điều chỉnh tỉ lệ để thẻ cân đối hơn
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final item = products[index];
              return _buildProductCard(context, item);
            },
          );
        },
      ),
    );
  }

  // Widget thẻ sản phẩm thiết kế mới
  Widget _buildProductCard(BuildContext context, Product product) {
    return GestureDetector(
      onTap: () => Get.to(() => ProductDetailPage(product: product)),
      onLongPress: () => _showDeleteDialog(context, product),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ảnh sản phẩm + Nhãn tồn kho
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                      child: DisplayImage(
                        imageUrl: product.imageUrl,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ),
                  ),
                  // Nhãn tồn kho (Low Stock Badge)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: product.stock <= 10
                            ? Colors.redAccent
                            : primaryColor.withOpacity(0.8),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        "Tồn: ${product.stock}",
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Thông tin chữ
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          product.provider,
                          style:
                              TextStyle(color: Colors.grey[600], fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    Text(
                      NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                          .format(product.price),
                      style: TextStyle(
                          color: primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inventory_2_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          const Text("Kho hàng đang trống",
              style: TextStyle(
                  color: Colors.grey,
                  fontSize: 16,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  // Dialog xác nhận xóa 
  void _showDeleteDialog(BuildContext context, Product product) {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 10),
            Text("Xác nhận xóa"),
          ],
        ),
        content: Text(
            "Bạn có chắc muốn xóa sản phẩm '${product.name}' khỏi kho không?"),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text("Hủy")),
          ElevatedButton(
            onPressed: () async {
              Get.back();
              final success = await Get.find<ProductController>().deleteProduct(product.id);
              if (success) {
                Get.snackbar("Thành công", "Đã xóa sản phẩm",
                    backgroundColor: Colors.green, colorText: Colors.white);
              } else {
                Get.snackbar("Thất bại", "Không thể xóa sản phẩm. Vui lòng kiểm tra lại.",
                    backgroundColor: Colors.redAccent, colorText: Colors.white);
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
            child: const Text("Xóa ngay"),
          ),
        ],
      ),
    );
  }
}
