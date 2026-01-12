import 'dart:convert';
import 'dart:io';
import 'package:ezbiz/models/supplier_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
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

  File? _newImageFile;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Khởi tạo các controller với dữ liệu cũ
    _nameController = TextEditingController(text: widget.supplier.name);
    _phoneController = TextEditingController(text: widget.supplier.phone);
    _emailController = TextEditingController(text: widget.supplier.email);
    _addressController = TextEditingController(text: widget.supplier.address);
    _descController = TextEditingController(text: widget.supplier.description);
  }

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 20,
    );
    if (pickedFile != null) setState(() => _newImageFile = File(pickedFile.path));
  }

  void _updateSupplier() async {
    if (_nameController.text.isEmpty || _phoneController.text.isEmpty) {
      Get.snackbar("Lỗi", "Tên và số điện thoại không được để trống");
      return;
    }

    setState(() => _isLoading = true);
    
    // Nếu có chọn ảnh mới thì convert sang Base64, nếu không thì giữ lại imageUrl cũ
    String? finalImageUrl = widget.supplier.imageUrl;
    if (_newImageFile != null) {
      finalImageUrl = base64Encode(_newImageFile!.readAsBytesSync());
    }

    Supplier updatedSupplier = Supplier(
      id: widget.supplier.id, // Quan trọng: Phải giữ nguyên ID cũ
      name: _nameController.text,
      phone: _phoneController.text,
      email: _emailController.text,
      address: _addressController.text,
      description: _descController.text,
      imageUrl: finalImageUrl,
    );

    try {
      await DatabaseService().updateSupplier(updatedSupplier);
      Get.back(); // Quay lại trang chi tiết
      Get.snackbar("Thành công", "Đã cập nhật thông tin", 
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
      appBar: AppBar(title: const Text("Sửa Nhà Cung Cấp"), foregroundColor: Colors.black, backgroundColor: Colors.white, elevation: 0),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                height: 120, width: 120,
                decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(60)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(60),
                  child: _newImageFile != null 
                    ? Image.file(_newImageFile!, fit: BoxFit.cover)
                    : DisplayImage(imageUrl: widget.supplier.imageUrl, width: 120, height: 120),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text("Chạm để thay ảnh", style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 30),
            _buildField(_nameController, "Tên nhà cung cấp", Icons.business),
            _buildField(_phoneController, "Số điện thoại", Icons.phone, isPhone: true),
            _buildField(_emailController, "Email", Icons.email),
            _buildField(_addressController, "Địa chỉ", Icons.location_on),
            _buildField(_descController, "Ghi chú", Icons.description, maxLines: 3),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity, height: 55,
              child: ElevatedButton(
                onPressed: _updateSupplier,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black, // Màu khác để phân biệt với nút Thêm
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))
                ),
                child: const Text("Cập Nhật Thông Tin", style: TextStyle(color: Colors.white, fontSize: 18)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController controller, String hint, IconData icon, {bool isPhone = false, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: TextField(
        controller: controller,
        keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
        maxLines: maxLines,
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: Colors.grey),
          hintText: hint,
          filled: true, fillColor: const Color(0xFFF2F0F5),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
        ),
      ),
    );
  }
}