import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:ezbiz/modules/warehouse/views/add_product.dart';
import 'package:ezbiz/modules/warehouse/views/product_detail.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AllProductsPage extends StatelessWidget {
  const AllProductsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Tất cả sản phẩm",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        centerTitle: true,
        // Thay đổi icon back theo ý bạn muốn ở lượt trước
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Get.back(),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF2211C2),
        onPressed: () => Get.to(() => const AddProductPage()),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
      body: StreamBuilder<List<Product>>(
        stream: DatabaseService().products,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text("Không có sản phẩm nào trong kho"));
          }

          final products = snapshot.data!;

          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.65,
              crossAxisSpacing: 15,
              mainAxisSpacing: 15,
            ),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final item = products[index];
              return _buildProductItem(context, item);
            },
          );
        },
      ),
    );
  }

  // --- Widget thẻ sản phẩm có tích hợp Nhấn Giữ ---
  Widget _buildProductItem(BuildContext context, Product product) {
    return GestureDetector(
      onTap: () => Get.to(() => ProductDetailPage(product: product)),
      // 1. TÍCH HỢP NHẤN GIỮ ĐỂ XÓA
      onLongPress: () => _showDeleteDialog(context, product),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(25),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: DisplayImage(
                  imageUrl: product.imageUrl,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            product.name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            product.provider,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
            maxLines: 1,
          ),
          Text(
            "${product.price} vnđ",
            style: const TextStyle(
                color: Color(0xFF2211C2),
                fontWeight: FontWeight.bold,
                fontSize: 14),
          ),
        ],
      ),
    );
  }

  // --- 2. DIALOG XÁC NHẬN XÓA NÂNG CẤP ---
  void _showDeleteDialog(BuildContext context, Product product) {
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon cảnh báo
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.delete_forever_rounded,
                    color: Colors.redAccent, size: 40),
              ),
              const SizedBox(height: 20),

              // Tiêu đề
              const Text(
                "Xác nhận xóa?",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),

              // Nội dung
              Text(
                "Bạn có chắc muốn xóa sản phẩm '${product.name}'? Thao tác này không thể hoàn tác.",
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.grey, fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 30),

              // Nút bấm
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Get.back(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        side: BorderSide(color: Colors.grey.shade300),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15)),
                      ),
                      child: const Text("Hủy",
                          style: TextStyle(color: Colors.black54)),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Get.back(); // Đóng dialog trước
                        await DatabaseService().deleteProduct(product.id);
                        Get.snackbar(
                          "Thành công",
                          "Đã xóa sản phẩm khỏi kho",
                          backgroundColor: Colors.green,
                          colorText: Colors.white,
                          snackPosition: SnackPosition.TOP,
                          margin: const EdgeInsets.all(15),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        backgroundColor: Colors.redAccent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15)),
                      ),
                      child: const Text("Xóa ngay",
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
      transitionCurve: Curves.easeInOutBack,
    );
  }
}
