import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/menu/views/fnb_category_detail_page.dart';
import 'package:ezbiz/modules/fnb/menu/views/food_items_page.dart';

class FnbCategoryListPage extends StatefulWidget {
  const FnbCategoryListPage({super.key});

  @override
  State<FnbCategoryListPage> createState() => _FnbCategoryListPageState();
}

class _FnbCategoryListPageState extends State<FnbCategoryListPage> {
  final FoodItemController controller = Get.put(FoodItemController());
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  void initState() {
    super.initState();
    // Tải thông tin danh mục và số lượng đếm từ API mới
    controller.loadFnbCategoriesData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Danh mục món ăn",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black, size: 20),
          onPressed: () => Get.back(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black),
            onPressed: () => controller.loadFnbCategoriesData(),
          )
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: primaryColor,
        onPressed: () => _showAddCategoryDialog(context, controller, primaryColor),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Obx(() {
        if (controller.isCategoriesDetailLoading.value && controller.fnbCategories.isEmpty) {
          return _buildShimmerList();
        }

        final categoriesList = controller.fnbCategories;
        final unclassifiedCount = controller.fnbCategoryCounts["Chưa phân loại"] ?? 0;

        int itemCount = categoriesList.length;
        if (unclassifiedCount > 0) {
          itemCount += 1;
        }

        if (itemCount == 0) {
          return const Center(
            child: Text(
              "Chưa có danh mục nào",
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => controller.loadFnbCategoriesData(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index < categoriesList.length) {
                // Danh mục tùy chỉnh tự tạo
                final catItem = categoriesList[index];
                final catId = catItem["id"] ?? "";
                final catName = catItem["name"] ?? "";
                final count = controller.fnbCategoryCounts[catName] ?? 0;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  elevation: 1,
                  shadowColor: Colors.black.withOpacity(0.05),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.restaurant, color: primaryColor, size: 20),
                    ),
                    title: Text(
                      catName,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    subtitle: Text(
                      "$count món ăn",
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                    ),
                    trailing: SizedBox(
                      width: 96,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: Colors.grey, size: 20),
                            onPressed: () => _showEditCategoryDialog(
                                context, controller, catId, catName, primaryColor),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                            onPressed: () =>
                                _confirmDeleteCategory(context, controller, catId, catName),
                          ),
                        ],
                      ),
                    ),
                    onTap: () {
                      Get.to(() => FnbCategoryDetailPage(categoryName: catName));
                    },
                  ),
                );
              } else {
                // Danh mục hệ thống "Chưa phân loại"
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  elevation: 1,
                  shadowColor: Colors.black.withOpacity(0.05),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.help_outline_rounded, color: primaryColor, size: 20),
                    ),
                    title: const Text(
                      "Chưa phân loại",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    subtitle: Text(
                      "$unclassifiedCount món ăn",
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                    onTap: () {
                      Get.to(() => const FnbCategoryDetailPage(categoryName: "Chưa phân loại"));
                    },
                  ),
                );
              }
            },
          ),
        );
      }),
    );
  }

  void _showAddCategoryDialog(BuildContext context, FoodItemController controller, Color primaryColor) {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Thêm danh mục món ăn",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: textController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: "Tên danh mục (ví dụ: Món Nhậu, Tráng Miệng)",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Hủy"),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      final name = textController.text.trim();
                      if (name.isNotEmpty) {
                        Navigator.pop(context);
                        final success = await controller.addCategory(name);
                        if (success) {
                          Get.snackbar(
                            "Thành công",
                            "Đã tạo danh mục '$name'",
                            backgroundColor: Colors.green,
                            colorText: Colors.white,
                            margin: const EdgeInsets.all(15),
                          );
                        } else {
                          Get.snackbar(
                            "Thất bại",
                            "Không thể tạo danh mục. Trùng tên hoặc lỗi kết nối!",
                            backgroundColor: Colors.red,
                            colorText: Colors.white,
                            margin: const EdgeInsets.all(15),
                          );
                        }
                      }
                    },
                    child: const Text("Thêm", style: TextStyle(color: Colors.white)),
                  )
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  void _showEditCategoryDialog(BuildContext context, FoodItemController controller, String id,
      String currentName, Color primaryColor) {
    final textController = TextEditingController(text: currentName);
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Sửa tên danh mục",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: textController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: "Nhập tên danh mục mới",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Hủy"),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      final name = textController.text.trim();
                      if (name.isNotEmpty && name != currentName) {
                        Navigator.pop(context);
                        final success = await controller.editCategory(id, name);
                        if (success) {
                          Get.snackbar(
                            "Thành công",
                            "Đã sửa tên danh mục thành '$name'",
                            backgroundColor: Colors.green,
                            colorText: Colors.white,
                            margin: const EdgeInsets.all(15),
                          );
                        } else {
                          Get.snackbar(
                            "Thất bại",
                            "Không thể sửa tên danh mục. Có thể bị trùng tên!",
                            backgroundColor: Colors.red,
                            colorText: Colors.white,
                            margin: const EdgeInsets.all(15),
                          );
                        }
                      } else {
                        Navigator.pop(context);
                      }
                    },
                    child: const Text("Lưu", style: TextStyle(color: Colors.white)),
                  )
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteCategory(BuildContext context, FoodItemController controller, String id, String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Xác nhận xóa"),
        content: Text(
            "Bạn có chắc chắn muốn xóa danh mục '$name'? Các món ăn thuộc danh mục này sẽ chuyển về nhóm 'Chưa phân loại'."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final success = await controller.removeCategory(id);
              if (success) {
                Get.snackbar(
                  "Thành công",
                  "Đã xóa danh mục '$name'",
                  backgroundColor: Colors.green,
                  colorText: Colors.white,
                  margin: const EdgeInsets.all(15),
                );
              } else {
                Get.snackbar(
                  "Thất bại",
                  "Không thể xóa danh mục này!",
                  backgroundColor: Colors.red,
                  colorText: Colors.white,
                  margin: const EdgeInsets.all(15),
                );
              }
            },
            child: const Text("Xóa", style: TextStyle(color: Colors.redAccent)),
          )
        ],
      ),
    );
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          elevation: 1,
          shadowColor: Colors.black.withOpacity(0.05),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const ShimmerPlaceholder(
                  width: 40,
                  height: 40,
                  borderRadius: 20,
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ShimmerPlaceholder(
                      width: 120,
                      height: 16,
                      borderRadius: 4,
                    ),
                    const SizedBox(height: 8),
                    const ShimmerPlaceholder(
                      width: 60,
                      height: 12,
                      borderRadius: 3,
                    ),
                  ],
                ),
                const Spacer(),
                const ShimmerPlaceholder(
                  width: 40,
                  height: 20,
                  borderRadius: 4,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
