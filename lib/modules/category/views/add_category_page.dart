import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AddCategoryPage extends StatefulWidget {
  const AddCategoryPage({super.key});

  @override
  State<AddCategoryPage> createState() => _AddCategoryPageState();
}

class _AddCategoryPageState extends State<AddCategoryPage> {
  final TextEditingController _nameController = TextEditingController();
  final DatabaseService _dbService = DatabaseService();
  bool _isLoading = false;

  // --- Logic Lưu Danh Mục ---
  void _handleSaveCategory() async {
    String name = _nameController.text.trim();

    if (name.isEmpty) {
      Get.snackbar("Thông báo", "Vui lòng nhập tên danh mục",
          backgroundColor: Colors.orangeAccent, colorText: Colors.white);
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _dbService.addCategory(name);
      Get.back();
      Get.snackbar("Thành công", "Đã thêm danh mục mới",
          backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar("Lỗi", "Không thể lưu danh mục: $e");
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
                              Icon(Icons.arrow_back_ios, size: 20, color: Colors.grey),
                              Text("Back", style: TextStyle(color: Colors.grey, fontSize: 18)),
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
                          const Text("Thêm danh mục",
                              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),
                          const Text("Phân loại sản phẩm giúp bạn quản lý kho dễ dàng hơn.",
                              style: TextStyle(color: Colors.grey, fontSize: 14)),
                          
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
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: "Tên danh mục (Vd: Điện tử, Đồ gia dụng...)",
                                fillColor: Colors.white,
                                filled: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(30),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          
                          const SizedBox(height: 50),
                          
                          // --- Nút Lưu ---
                          SizedBox(
                            width: double.infinity,
                            height: 55,
                            child: ElevatedButton(
                              onPressed: _handleSaveCategory,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2211C2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                elevation: 0,
                              ),
                              child: const Text("Lưu danh mục",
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