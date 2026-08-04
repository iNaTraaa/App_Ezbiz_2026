import 'dart:io';
import 'package:ezbiz/core/services/upload_service.dart';
import 'package:ezbiz/modules/supplier/models/supplier_model.dart';
import 'package:ezbiz/modules/category/views/add_category_page.dart';
import 'package:ezbiz/modules/supplier/controllers/supplier_controller.dart';
import 'package:ezbiz/modules/category/controllers/category_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

class AddSupplierPage extends StatefulWidget {
  const AddSupplierPage({super.key});

  @override
  State<AddSupplierPage> createState() => _AddSupplierPageState();
}

class _AddSupplierPageState extends State<AddSupplierPage> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _descController = TextEditingController();
  final _debtController = TextEditingController(text: "0");

  // Đổi từ String đơn lẻ sang List để lưu nhiều lựa chọn
  List<String> _selectedCategories = [];
  File? _imageFile;
  bool _isLoading = false;
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _descController.dispose();
    _debtController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 50,
    );
    if (pickedFile != null) setState(() => _imageFile = File(pickedFile.path));
  }

  // --- HÀM CHỌN NHIỀU DANH MỤC (Multi-select Bottom Sheet) ---
  void _showCategoryPicker() {
    Get.bottomSheet(
      // Sử dụng StatefulBuilder để cập nhật trạng thái Checkbox ngay trong BottomSheet
      StatefulBuilder(builder: (context, setSheetState) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
                topLeft: Radius.circular(30), topRight: Radius.circular(30)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(10))),
              const SizedBox(height: 15),
              const Text("Chọn các phân loại",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Divider(),
              Flexible(
                child: StreamBuilder<List<String>>(
                  stream: CategoryController().getExistingCategories(),
                  builder: (context, snapshot) {
                    List<String> categories = snapshot.data ?? [];
                    if (categories.isEmpty)
                      return const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text("Chưa có danh mục nào"));

                    return ListView.builder(
                      shrinkWrap: true,
                      itemCount: categories.length,
                      itemBuilder: (context, index) {
                        final cat = categories[index];
                        final isSelected = _selectedCategories.contains(cat);
                        return CheckboxListTile(
                          title: Text(cat),
                          value: isSelected,
                          activeColor: primaryColor,
                          onChanged: (bool? value) {
                            // Cập nhật trạng thái cho cả trang và BottomSheet
                            setSheetState(() {
                              if (value == true) {
                                _selectedCategories.add(cat);
                              } else {
                                _selectedCategories.remove(cat);
                              }
                            });
                            setState(
                                () {}); // Cập nhật Chip hiển thị ở trang chính
                          },
                        );
                      },
                    );
                  },
                ),
              ),
              const Divider(),
              // Nút thêm danh mục mới và Nút Xác nhận
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Column(
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        Get.back();
                        Get.to(() => const AddCategoryPage());
                      },
                      icon: const Icon(Icons.add_circle_outline,
                          color: Colors.orange),
                      label: const Text("Tạo danh mục mới",
                          style: TextStyle(color: Colors.orange)),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () => Get.back(),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15))),
                        child: const Text("XÁC NHẬN",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              )
            ],
          ),
        );
      }),
      isScrollControlled: true,
    );
  }

  void _saveSupplier() async {
    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty) {
      Get.snackbar(
          "Thiếu thông tin", "Vui lòng nhập đầy đủ Tên và Số điện thoại ",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }

    if (_selectedCategories.isEmpty) {
      Get.snackbar("Lưu ý", "Hãy chọn ít nhất một phân loại hàng",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }

    setState(() => _isLoading = true);
    try {
      String? finalImageUrl;
      if (_imageFile != null) {
        finalImageUrl = await UploadService.uploadImage(_imageFile!);
        if (finalImageUrl == null) {
          Get.snackbar("Lỗi", "Không thể tải ảnh đại diện lên server",
              backgroundColor: Colors.red, colorText: Colors.white);
          setState(() => _isLoading = false);
          return;
        }
      }

      Supplier newSupplier = Supplier(
        id: '',
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        address: _addressController.text.trim(),
        description: _descController.text.trim(),
        imageUrl: finalImageUrl,
        categories: _selectedCategories, // Gửi List lên Database
        debt: double.tryParse(_debtController.text) ?? 0.0,
      );

      await SupplierController().addSupplier(newSupplier);
      Get.back();
      Get.snackbar("Thành công", "Đã thêm nhà cung cấp",
          backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar("Lỗi", "Không thể lưu: $e",
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Thêm Nhà Cung Cấp",
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
        leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            onPressed: () => Get.back()),
      ),
      body: Stack(
        children: [
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 120),
                  child: Column(
                    children: [
                      // Avatar Picker 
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
                                        width: 4)),
                                child: _imageFile != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(60),
                                        child: Image.file(_imageFile!,
                                            fit: BoxFit.cover))
                                    : Icon(Icons.add_a_photo_outlined,
                                        size: 40, color: primaryColor),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 4,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                      color: primaryColor,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.white, width: 2)),
                                  child: const Icon(Icons.add,
                                      color: Colors.white, size: 16),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),

                      _buildField(_nameController, "Tên nhà cung cấp",
                          Icons.business_outlined),
                      _buildField(_phoneController, "Số điện thoại",
                          Icons.phone_android_outlined,
                          isPhone: true),

                      // --- Ô HIỂN THỊ CÁC CATEGORY ĐÃ CHỌN ---
                      GestureDetector(
                        onTap: _showCategoryPicker,
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(vertical: 10),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                              color: const Color(0xFFF2F0F5),
                              borderRadius: BorderRadius.circular(20)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Phân loại hàng cung cấp",
                                  style: TextStyle(
                                      color: Colors.grey, fontSize: 11)),
                              const SizedBox(height: 8),
                              _selectedCategories.isEmpty
                                  ? Text("Nhấn để chọn danh mục",
                                      style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 15))
                                  : Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: _selectedCategories
                                          .map((cat) => Chip(
                                                label: Text(cat,
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.white)),
                                                backgroundColor: primaryColor,
                                                deleteIcon: const Icon(
                                                    Icons.close,
                                                    size: 14,
                                                    color: Colors.white),
                                                onDeleted: () {
                                                  setState(() {
                                                    _selectedCategories
                                                        .remove(cat);
                                                  });
                                                },
                                              ))
                                          .toList(),
                                    ),
                            ],
                          ),
                        ),
                      ),

                      _buildField(_emailController, "Email liên hệ",
                          Icons.email_outlined),
                      _buildField(_addressController, "Địa chỉ trụ sở",
                          Icons.map_outlined),
                      _buildField(_debtController, "Công nợ đầu kỳ (VNĐ)",
                          Icons.account_balance_wallet_outlined,
                          isPhone: true),
                      _buildField(
                          _descController, "Ghi chú", Icons.notes_outlined,
                          maxLines: 3),
                    ],
                  ),
                ),

          // Nút xác nhận cố định
          if (!_isLoading)
            Positioned(
              bottom: 20,
              left: 24,
              right: 24,
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _saveSupplier,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      elevation: 4,
                      shadowColor: primaryColor.withOpacity(0.4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18))),
                  child: const Text("XÁC NHẬN LƯU",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1)),
                ),
              ),
            )
        ],
      ),
    );
  }

  Widget _buildField(
      TextEditingController controller, String label, IconData icon,
      {bool isPhone = false, int maxLines = 1}) {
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
              borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(color: primaryColor.withOpacity(0.5))),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
        ),
      ),
    );
  }
}
