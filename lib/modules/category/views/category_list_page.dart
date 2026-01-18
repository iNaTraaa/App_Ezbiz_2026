import 'package:ezbiz/modules/category/models/category_model.dart';
import 'package:ezbiz/modules/category/views/add_category_page.dart';
import 'package:ezbiz/modules/category/views/category_detail_page.dart';
import 'package:ezbiz/modules/category/controllers/category_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

// Trang danh sách danh mục - hiển thị tất cả danh mục sản phẩm đang có
class CategoryListPage extends StatelessWidget {
  const CategoryListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Danh mục",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      // Nút thêm danh mục mới - chuyển đến trang AddCategoryPage
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF2211C2),
        onPressed: () => Get.to(() => const AddCategoryPage()),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      // Lắng nghe realtime danh sách danh mục từ Firestore
      body: StreamBuilder<List<Category>>(
        stream: CategoryController().categories,
        builder: (context, snapshot) {
          // Hiển thị loading khi đang tải dữ liệu
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          // Thông báo nếu chưa có danh mục nào
          if (!snapshot.hasData || snapshot.data!.isEmpty)
            return const Center(child: Text("Chưa có danh mục nào"));

          final items = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              // Widget cho phép vuốt để xóa danh mục
              return Dismissible(
                key: Key(item.id),
                direction: DismissDirection.endToStart,
                // Nền màu đỏ khi vuốt xóa
                background: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(15)),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                // Gọi xóa danh mục khi vuốt xong
                onDismissed: (dir) =>
                    CategoryController().deleteCategory(item.id),
                child: Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15)),
                  child: ListTile(
                    title: Text(item.name,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    // Nhấn vào để xem chi tiết danh mục
                    onTap: () =>
                        Get.to(() => CategoryDetailPage(category: item)),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
