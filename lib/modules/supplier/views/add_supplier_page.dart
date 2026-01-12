import 'dart:convert';
import 'dart:io';
import 'package:ezbiz/models/supplier_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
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

  File? _imageFile;
  bool _isLoading = false;

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 20,
    );
    if (pickedFile != null) setState(() => _imageFile = File(pickedFile.path));
  }

  void _saveSupplier() async {
    if (_nameController.text.isEmpty || _phoneController.text.isEmpty) {
      Get.snackbar("Lỗi", "Vui lòng nhập tên và số điện thoại",
          backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }

    setState(() => _isLoading = true);
    String? base64Image =
        _imageFile != null ? base64Encode(_imageFile!.readAsBytesSync()) : null;

    Supplier newSupplier = Supplier(
      id: '',
      name: _nameController.text,
      phone: _phoneController.text,
      email: _emailController.text,
      address: _addressController.text,
      description: _descController.text,
      imageUrl: base64Image,
    );

    try {
      await DatabaseService().addSupplier(newSupplier);
      Get.back();
      Get.snackbar("Thành công", "Đã thêm nhà cung cấp",
          backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar("Lỗi", "Không thể thêm: $e",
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
          title: const Text("Thêm Nhà Cung Cấp"),
          backgroundColor: Colors.white,
          elevation: 0,
          foregroundColor: Colors.black),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _pickImage,
                    child: Container(
                      height: 120,
                      width: 120,
                      decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(60)),
                      child: _imageFile != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(60),
                              child: Image.file(_imageFile!, fit: BoxFit.cover))
                          : const Icon(Icons.camera_alt,
                              size: 40, color: Colors.grey),
                    ),
                  ),
                  const SizedBox(height: 30),
                  _buildField(
                      _nameController, "Tên nhà cung cấp", Icons.business),
                  _buildField(_phoneController, "Số điện thoại", Icons.phone,
                      isPhone: true),
                  _buildField(_emailController, "Email", Icons.email),
                  _buildField(_addressController, "Địa chỉ", Icons.location_on),
                  _buildField(
                      _descController, "Ghi chú mặt hàng", Icons.description,
                      maxLines: 3),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _saveSupplier,
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2211C2),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30))),
                      child: const Text("Lưu Nhà Cung Cấp",
                          style: TextStyle(color: Colors.white, fontSize: 18)),
                    ),
                  )
                ],
              ),
            ),
    );
  }

  Widget _buildField(
      TextEditingController controller, String hint, IconData icon,
      {bool isPhone = false, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: TextField(
        controller: controller,
        keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
        maxLines: maxLines,
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: Colors.grey),
          hintText: hint,
          filled: true,
          fillColor: const Color(0xFFF2F0F5),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide.none),
        ),
      ),
    );
  }
}
