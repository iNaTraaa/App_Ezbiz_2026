import 'dart:io';
import 'package:ezbiz/core/services/upload_service.dart';
import 'package:ezbiz/modules/supplier/models/supplier_model.dart';
import 'package:ezbiz/modules/category/views/add_category_page.dart';
import 'package:ezbiz/modules/supplier/controllers/supplier_controller.dart';
import 'package:ezbiz/modules/category/controllers/category_controller.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

class EditSupplierPage extends StatefulWidget {
  final Supplier supplier;
  const EditSupplierPage({super.key, required this.supplier});

  @override
  State<EditSupplierPage> createState() => _EditSupplierPageState();
}

class _EditSupplierPageState extends State<EditSupplierPage> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  late TextEditingController _addressController;
  late TextEditingController _descController;
  late TextEditingController _debtController;

  // THAY ĐỔI: Chuyển từ String sang List để chứa nhiều danh mục
  List<String> _selectedCategories = [];
  File? _newImageFile;
  bool _isLoading = false;
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.supplier.name);
    _phoneController = TextEditingController(text: widget.supplier.phone);
    _emailController = TextEditingController(text: widget.supplier.email);
    _addressController = TextEditingController(text: widget.supplier.address);
    _descController = TextEditingController(text: widget.supplier.description);
    _debtController =
        TextEditingController(text: widget.supplier.debt.toString());

    // Khởi tạo danh sách danh mục từ dữ liệu hiện có của nhà cung cấp
    _selectedCategories = List<String>.from(widget.supplier.categories);
  }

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

  // --- HÀM CHỌN NHIỀU DANH MỤC (Multi-select Bottom Sheet) ---
  void _showCategoryPicker() {
    Get.bottomSheet(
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
                    return ListView(
                      shrinkWrap: true,
                      children: [
                        ...categories.map((cat) => CheckboxListTile(
                              title: Text(cat),
                              value: _selectedCategories.contains(cat),
                              activeColor: primaryColor,
                              onChanged: (bool? value) {
                                // Cập nhật trạng thái cho cả BottomSheet và Trang chính
                                setSheetState(() {
                                  if (value == true) {
                                    _selectedCategories.add(cat);
                                  } else {
                                    _selectedCategories.remove(cat);
                                  }
                                });
                                setState(() {});
                              },
                            )),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.add_circle_outline,
                              color: Colors.orange),
                          title: const Text("Thêm danh mục mới",
                              style: TextStyle(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.bold)),
                          onTap: () {
                            Get.back();
                            Get.to(() => const AddCategoryPage());
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () => Get.back(),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: const Text("XÁC NHẬN",
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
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

  // --- CẬP NHẬT DỮ LIỆU ---
  void _updateSupplier() async {
    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty) {
      Get.snackbar("Thiếu thông tin", "Tên và Số điện thoại là bắt buộc",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? finalImageUrl = widget.supplier.imageUrl;
      if (_newImageFile != null) {
        finalImageUrl = await UploadService.uploadImage(_newImageFile!);
        if (finalImageUrl == null) {
          Get.snackbar("Lỗi", "Không thể tải ảnh mới lên server",
              backgroundColor: Colors.red, colorText: Colors.white);
          setState(() => _isLoading = false);
          return;
        }
      }

      Supplier updatedSupplier = Supplier(
        id: widget.supplier.id,
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        address: _addressController.text.trim(),
        description: _descController.text.trim(),
        imageUrl: finalImageUrl,
        // Gửi danh sách đã chọn (nếu trống thì để mặc định)
        categories: _selectedCategories.isEmpty
            ? ["Chưa phân loại"]
            : _selectedCategories,
        debt: double.tryParse(_debtController.text) ?? 0.0,
      );

      await SupplierController().updateSupplier(updatedSupplier);

      // Trả dữ liệu mới về trang trước
      Get.back(result: updatedSupplier);

      Get.snackbar("Thành công", "Đã cập nhật thông tin nhà cung cấp",
          backgroundColor: Colors.green,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP);
    } catch (e) {
      Get.snackbar("Lỗi", "Cập nhật thất bại: $e",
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
        title: const Text("Sửa Nhà Cung Cấp",
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.black),
            onPressed: () => Get.back()),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 120),
            child: Column(
              children: [
                // Ảnh đại diện 
                Center(
                  child: Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: primaryColor.withOpacity(0.1),
                                width: 5)),
                        child: CircleAvatar(
                          radius: 60,
                          backgroundColor: Colors.grey[100],
                          backgroundImage: _newImageFile != null
                              ? FileImage(_newImageFile!)
                              : null,
                          child: _newImageFile == null
                              ? ClipOval(
                                  child: DisplayImage(
                                      imageUrl: widget.supplier.imageUrl,
                                      width: 120,
                                      height: 120))
                              : null,
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 4,
                        child: GestureDetector(
                          onTap: () async {
                            final picked = await ImagePicker().pickImage(
                                source: ImageSource.gallery,
                                maxWidth: 600,
                                imageQuality: 50);
                            if (picked != null)
                              setState(() => _newImageFile = File(picked.path));
                          },
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: primaryColor,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2)),
                            child: const Icon(Icons.camera_alt,
                                color: Colors.white, size: 20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),

                _buildField(_nameController, "Tên nhà cung cấp",
                    Icons.business_outlined),
                _buildField(_phoneController, "Số điện thoại",
                    Icons.phone_android_outlined,
                    isPhone: true),

                // HIỂN THỊ DANH SÁCH DANH MỤC DẠNG CHIP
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
                            style: TextStyle(color: Colors.grey, fontSize: 11)),
                        const SizedBox(height: 8),
                        _selectedCategories.isEmpty
                            ? Text("Nhấn để chọn danh mục",
                                style: TextStyle(
                                    color: Colors.grey[600], fontSize: 15))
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
                                          deleteIcon: const Icon(Icons.close,
                                              size: 14, color: Colors.white),
                                          onDeleted: () {
                                            setState(() {
                                              _selectedCategories.remove(cat);
                                            });
                                          },
                                        ))
                                    .toList(),
                              ),
                      ],
                    ),
                  ),
                ),

                _buildField(
                    _emailController, "Email liên hệ", Icons.email_outlined),
                _buildField(
                    _addressController, "Địa chỉ trụ sở", Icons.map_outlined),
                _buildField(_debtController, "Số tiền nợ (VNĐ)",
                    Icons.account_balance_wallet_outlined,
                    isPhone: true),
                _buildField(
                    _descController, "Ghi chú thêm", Icons.notes_outlined,
                    maxLines: 3),
              ],
            ),
          ),

          // Nút Lưu cố định ở dưới cùng
          Positioned(
            bottom: 20,
            left: 24,
            right: 24,
            child: SizedBox(
              height: 55,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _updateSupplier,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("LƯU THAY ĐỔI",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
              ),
            ),
          ),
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
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
        ),
      ),
    );
  }
}
