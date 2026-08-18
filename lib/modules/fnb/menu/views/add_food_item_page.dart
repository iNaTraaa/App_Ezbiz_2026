import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';

class AddFoodItemPage extends StatefulWidget {
  const AddFoodItemPage({super.key});

  @override
  State<AddFoodItemPage> createState() => _AddFoodItemPageState();
}

class _AddFoodItemPageState extends State<AddFoodItemPage> {
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _descController = TextEditingController();

  String? _selectedCategory;
  File? _imageFile;
  bool _isLoading = false;
  final Color primaryColor = const Color(0xFF2211C2);

  final FoodItemController _foodItemController = Get.find<FoodItemController>();

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 70,
    );
    if (pickedFile != null) {
      setState(() => _imageFile = File(pickedFile.path));
    }
  }

  void _showCategoryPicker() {
    Get.bottomSheet(
      StatefulBuilder(builder: (context, setSheetState) {
        final cats = _foodItemController.categories.where((cat) => cat != "Tất cả").toList();

        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                "Chọn danh mục phân loại",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              Flexible(
                child: cats.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text("Chưa có danh mục nào"),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: cats.length,
                        itemBuilder: (context, index) {
                          final cat = cats[index];
                          final isSelected = _selectedCategory == cat;
                          return RadioListTile<String>(
                            title: Text(cat),
                            value: cat,
                            groupValue: _selectedCategory,
                            activeColor: primaryColor,
                            onChanged: (String? value) {
                              setSheetState(() {
                                _selectedCategory = value;
                              });
                              setState(() {});
                              Get.back();
                            },
                          );
                        },
                      ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Get.back();
                      _showCreateNewCategoryDialog();
                    },
                    icon: const Icon(Icons.add_circle_outline, color: Colors.orange),
                    label: const Text(
                      "Nhập danh mục mới...",
                      style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.orange),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                ),
              )
            ],
          ),
        );
      }),
      isScrollControlled: true,
    );
  }

  void _showCreateNewCategoryDialog() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Tạo danh mục mới"),
        content: TextField(
          controller: textController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: "Nhập tên danh mục (Ví dụ: Đồ ăn, Nước uống...)",
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              final newCat = textController.text.trim();
              if (newCat.isNotEmpty) {
                setState(() {
                  _selectedCategory = newCat;
                });
                Navigator.pop(context);
              }
            },
            child: const Text("Xác nhận", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  void _saveFoodItem() async {
    final name = _nameController.text.trim();
    final price = double.tryParse(_priceController.text.trim()) ?? 0;
    final desc = _descController.text.trim();

    if (name.isEmpty || price <= 0) {
      Get.snackbar(
        "Thiếu thông tin",
        "Vui lòng nhập đầy đủ Tên món và Giá bán hợp lệ",
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      Get.snackbar(
        "Thiếu thông tin",
        "Vui lòng chọn danh mục phân loại món ăn",
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final success = await _foodItemController.addNewFoodItem(name, price, _selectedCategory!, desc, _imageFile);
      if (success) {
        Get.back();
        Get.snackbar(
          "Thành công",
          "Đã thêm món '$name' vào thực đơn",
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
      } else {
        Get.snackbar(
          "Thất bại",
          "Không thể thêm món ăn mới. Vui lòng kiểm tra kết nối!",
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      Get.snackbar(
        "Lỗi",
        "Không thể lưu: $e",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Thêm Món Ăn Mới",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Get.back(),
        ),
      ),
      body: Stack(
        children: [
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 120),
                  child: Column(
                    children: [
                      // Avatar Chọn hình ảnh món ăn
                      Center(
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Stack(
                            children: [
                              Container(
                                height: 120,
                                width: 120,
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: primaryColor.withOpacity(0.2),
                                    width: 4,
                                  ),
                                ),
                                child: _imageFile != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(60),
                                        child: Image.file(_imageFile!, fit: BoxFit.cover),
                                      )
                                    : Icon(Icons.add_a_photo_outlined, size: 40, color: primaryColor),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 4,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: primaryColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(Icons.add, color: Colors.white, size: 16),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),

                      _buildField(_nameController, "Tên món ăn, đồ uống", Icons.restaurant_menu_outlined),
                      _buildField(_priceController, "Giá bán (VNĐ)", Icons.monetization_on_outlined, isPhone: true),

                      // Ô chọn danh mục món ăn
                      GestureDetector(
                        onTap: _showCategoryPicker,
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(vertical: 10),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F0F5),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Danh mục phân loại",
                                style: TextStyle(color: Colors.grey, fontSize: 11),
                              ),
                              const SizedBox(height: 8),
                              _selectedCategory == null || _selectedCategory!.isEmpty
                                  ? Text(
                                      "Nhấn để chọn danh mục",
                                      style: TextStyle(color: Colors.grey[600], fontSize: 15),
                                    )
                                  : Chip(
                                      label: Text(
                                        _selectedCategory!,
                                        style: const TextStyle(fontSize: 12, color: Colors.white),
                                      ),
                                      backgroundColor: primaryColor,
                                      deleteIcon: const Icon(Icons.close, size: 14, color: Colors.white),
                                      onDeleted: () {
                                        setState(() {
                                          _selectedCategory = null;
                                        });
                                      },
                                    ),
                            ],
                          ),
                        ),
                      ),

                      _buildField(_descController, "Mô tả chi tiết", Icons.notes_outlined, maxLines: 3),
                    ],
                  ),
                ),

          // Nút xác nhận lưu cố định ở chân trang
          if (!_isLoading)
            Positioned(
              bottom: 20,
              left: 24,
              right: 24,
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _saveFoodItem,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    elevation: 4,
                    shadowColor: primaryColor.withOpacity(0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text(
                    "XÁC NHẬN LƯU",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
              ),
            )
        ],
      ),
    );
  }

  Widget _buildField(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool isPhone = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: TextField(
        controller: controller,
        keyboardType: isPhone ? TextInputType.number : TextInputType.text,
        maxLines: maxLines,
        style: const TextStyle(fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.grey, fontSize: 14),
          prefixIcon: Icon(icon, color: Colors.grey[600], size: 22),
          filled: true,
          fillColor: const Color(0xFFF2F0F5),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: BorderSide(color: primaryColor.withOpacity(0.5)),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
        ),
      ),
    );
  }
}
