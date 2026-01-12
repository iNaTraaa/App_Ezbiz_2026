import 'package:ezbiz/models/category_model.dart';
import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:ezbiz/modules/warehouse/views/all_product.dart';
import 'package:ezbiz/modules/warehouse/views/product_detail.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ProductBody extends StatefulWidget {
  const ProductBody({super.key});

  @override
  State<ProductBody> createState() => _ProductBodyState();
}

class _ProductBodyState extends State<ProductBody> {
  // Biến lưu trữ danh mục đang được chọn. Mặc định là "Phân loại"
  String _selectedCategory = "Phân loại";

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Thanh phân loại (Tags) có đếm số lượng và tương tác
          const SizedBox(height: 10),
          _buildCategoryTags(),

          // 2. Phần Bán chạy nhất (Hiển thị sản phẩm theo danh mục đã chọn)
          _buildSectionHeader("Bán chạy nhất", context),
          _buildProductHorizontalList(
              DatabaseService().getFilteredProducts(_selectedCategory)),

          // 3. Phần Tất cả sản phẩm (Hiển thị sản phẩm theo danh mục đã chọn)
          _buildSectionHeader("Tất cả sản phẩm", context),
          _buildProductHorizontalList(
              DatabaseService().getFilteredProducts(_selectedCategory)),

          const SizedBox(height: 100), // Khoảng trống FAB
        ],
      ),
    );
  }

  // --- UI: Tiêu đề mục ---
  Widget _buildSectionHeader(String title, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF333333),
            ),
          ),
          GestureDetector(
            onTap: () => Get.to(() => const AllProductsPage()),
            child: const Row(
              children: [
                Text("Xem thêm",
                    style: TextStyle(color: Colors.grey, fontSize: 16)),
                Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- UI: Danh sách Tags phân loại lấy động + Đếm số lượng + Tương tác lọc ---
  Widget _buildCategoryTags() {
    return SizedBox(
      height: 45,
      child: StreamBuilder<List<Category>>(
        stream: DatabaseService().categories,
        builder: (context, catSnapshot) {
          return StreamBuilder<Map<String, int>>(
            stream:
                DatabaseService().categoryCounts, // Stream đếm số lượng từ CRUD
            builder: (context, countSnapshot) {
              List<String> displayCategories = ["Phân loại"];
              if (catSnapshot.hasData) {
                displayCategories
                    .addAll(catSnapshot.data!.map((c) => c.name).toList());
              }

              final counts = countSnapshot.data ?? {};
              int totalProducts =
                  counts.values.fold(0, (sum, count) => sum + count);

              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 16),
                itemCount: displayCategories.length,
                itemBuilder: (context, index) {
                  String catName = displayCategories[index];
                  bool isSelected = _selectedCategory == catName;
                  int count =
                      index == 0 ? totalProducts : (counts[catName] ?? 0);

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedCategory = catName;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 25),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: 14,
                                color: isSelected ? Colors.black : Colors.grey,
                              ),
                              children: [
                                TextSpan(
                                  text: catName,
                                  style: TextStyle(
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal),
                                ),
                                TextSpan(
                                  text: " ($count)",
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isSelected
                                        ? const Color.fromARGB(255, 8, 88, 207)
                                        : Colors.grey.shade400,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Chấm nhỏ dưới tên phân loại
                          // if (isSelected)
                          //   Container(
                          //     margin: const EdgeInsets.only(top: 4),
                          //     height: 4,
                          //     width: 4,
                          //     decoration: const BoxDecoration(
                          //         color: Color(0xFF2211C2),
                          //         shape: BoxShape.circle),
                          //   )
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  // --- LOGIC + UI: Danh sách sản phẩm cuộn ngang có nhận tham số Stream để lọc ---
  Widget _buildProductHorizontalList(Stream<List<Product>> productStream) {
    return SizedBox(
      height: 280,
      child: StreamBuilder<List<Product>>(
        stream: productStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text("Không có sản phẩm trong danh mục này",
                  style: TextStyle(color: Colors.grey)),
            );
          }

          final products = snapshot.data!;

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: 16),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final item = products[index];
              return _buildProductCard(item, context);
            },
          );
        },
      ),
    );
  }

  // --- UI: Chi tiết từng thẻ sản phẩm ---
  Widget _buildProductCard(Product product, BuildContext context) {
    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onLongPress: () => _confirmDelete(context, product.id),
            onTap: () => Get.to(() => ProductDetailPage(product: product)),
            child: Container(
              height: 180,
              width: 150,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(25),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: DisplayImage(
                  imageUrl: product.imageUrl,
                  width: 150,
                  height: 180,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            product.name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            product.provider,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            "${product.price} vnđ",
            style: const TextStyle(
                fontWeight: FontWeight.w600, color: Colors.lightBlue),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, String id) {
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30)), // Bo góc đồng bộ với app
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min, // Dialog co giãn theo nội dung
            children: [
              // 1. Icon cảnh báo nổi bật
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

              // 2. Tiêu đề
              const Text(
                "Xác nhận xóa?",
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
              const SizedBox(height: 10),

              // 3. Nội dung thông báo
              const Text(
                "Dữ liệu sản phẩm sẽ bị xóa vĩnh viễn khỏi kho hàng.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 30),

              // 4. Hàng nút bấm
              Row(
                children: [
                  // Nút Hủy
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: () => Get.back(),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.grey.shade300),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15)),
                        ),
                        child: const Text("Hủy",
                            style: TextStyle(
                                color: Colors.black54,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),

                  // Nút Xóa
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () {
                          DatabaseService().deleteProduct(id);
                          Get.back();
                          Get.snackbar(
                              "Thông báo", "Đã xóa sản phẩm thành công",
                              backgroundColor: Colors.green,
                              colorText: Colors.white);
                        },
                        style: ElevatedButton.styleFrom(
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
                  ),
                ],
              )
            ],
          ),
        ),
      ),
      transitionCurve: Curves.easeInOutBack, // Hiệu ứng hiện ra mượt mà
    );
  }
}
