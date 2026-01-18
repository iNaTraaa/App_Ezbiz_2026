import 'package:ezbiz/modules/category/models/category_model.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/category/views/edit_category_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/warehouse/views/product_detail.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

// Trang chi tiết danh mục - hiển thị danh sách sản phẩm thuộc danh mục đã chọn
class CategoryDetailPage extends StatelessWidget {
  // Đối tượng danh mục được truyền từ trang danh sách
  final Category category;
  const CategoryDetailPage({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      // Thanh tiêu đề hiển thị tên danh mục
      appBar: AppBar(
        title: Text(category.name),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          // Nút chỉnh sửa danh mục - chuyển đến trang EditCategoryPage
          IconButton(
            icon: const Icon(Icons.edit_note),
            onPressed: () => Get.to(() => EditCategoryPage(category: category)),
          )
        ],
      ),
      // Lắng nghe realtime danh sách sản phẩm theo danh mục từ Firestore
      body: StreamBuilder<List<Product>>(
        stream: ProductController().getProductsByCategory(category.name),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.isEmpty)
            return const Center(child: Text("Không có sản phẩm nào"));
          final products = snapshot.data!;
          // Danh sách sản phẩm cuộn dọc
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final p = products[index];
              // Mỗi item sản phẩm: ảnh, tên, SKU, giá
              return ListTile(
                // Nhấn vào để xem chi tiết sản phẩm
                onTap: () => Get.to(() => ProductDetailPage(product: p)),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child:
                      DisplayImage(imageUrl: p.imageUrl, width: 50, height: 50),
                ),
                title: Text(p.name),
                subtitle: Text("SKU: ${p.sku}"),
                trailing: Text(
                    NumberFormat.currency(
                            locale: 'vi_VN', symbol: 'đ', decimalDigits: 0)
                        .format(p.price),
                    style: const TextStyle(
                        color: Colors.blue, fontWeight: FontWeight.bold)),
              );
            },
          );
        },
      ),
    );
  }
}
