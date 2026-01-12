import 'package:ezbiz/models/category_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class EditCategoryPage extends StatefulWidget {
  final Category category; // Nhận dữ liệu danh mục cần sửa

  const EditCategoryPage({super.key, required this.category});

  @override
  State<EditCategoryPage> createState() => _EditCategoryPageState();
}

class _EditCategoryPageState extends State<EditCategoryPage> {
  late TextEditingController _nameController;
  final DatabaseService _dbService = DatabaseService();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Khởi tạo controller với tên hiện tại của danh mục
    _nameController = TextEditingController(text: widget.category.name);
  }

  // --- Logic Cập Nhật Danh Mục ---
  void _handleUpdateCategory() async {
    String newName = _nameController.text.trim();

    if (newName.isEmpty) {
      Get.snackbar("Thông báo", "Tên danh mục không được để trống",
          backgroundColor: Colors.orangeAccent, colorText: Colors.white);
      return;
    }

    // Nếu không có thay đổi gì thì chỉ cần quay lại
    if (newName == widget.category.name) {
      Get.back();
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Tạo đối tượng Category mới với ID cũ và tên mới
      Category updatedCategory = Category(
        id: widget.category.id,
        name: newName,
      );

      await _dbService.updateCategory(updatedCategory);

      Get.back(); // Quay về trang chi tiết hoặc danh sách
      Get.snackbar("Thành công", "Đã cập nhật tên danh mục",
          backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar("Lỗi", "Không thể cập nhật: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  const SizedBox(height: 10),
                  // --- Header ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Get.back(),
                          child: const Row(
                            children: [
                              Icon(Icons.arrow_back,
                                  size: 25,
                                  color: Color.fromARGB(255, 0, 0, 0)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 20),
                          const Text("Chỉnh sửa danh mục",
                              style: TextStyle(
                                  fontSize: 26, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),
                          Text("Đang sửa: ${widget.category.name}",
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 14)),

                          const SizedBox(height: 40),

                          // --- Khung nhập liệu ---
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2F0F5),
                              borderRadius: BorderRadius.circular(25),
                            ),
                            child: TextField(
                              controller: _nameController,
                              decoration: InputDecoration(
                                hintText: "Tên danh mục mới",
                                fillColor: Colors.white,
                                filled: true,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 18),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(30),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 50),

                          // --- Nút Cập nhật ---
                          SizedBox(
                            width: double.infinity,
                            height: 55,
                            child: ElevatedButton(
                              onPressed: _handleUpdateCategory,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors
                                    .black, // Màu đen để phân biệt với nút Thêm
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                elevation: 0,
                              ),
                              child: const Text("Lưu thay đổi",
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                            ),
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
}
