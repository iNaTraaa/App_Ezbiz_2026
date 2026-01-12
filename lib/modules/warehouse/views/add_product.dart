import 'dart:convert';
import 'dart:io';
import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/models/supplier_model.dart';
import 'package:ezbiz/models/category_model.dart'; // 1. Thêm model Category
import 'package:ezbiz/modules/category/views/add_category_page.dart';
import 'package:ezbiz/modules/supplier/views/add_supplier_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';

class AddProductPage extends StatefulWidget {
  const AddProductPage({super.key});

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _skuController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _stockController = TextEditingController();
  final TextEditingController _descController = TextEditingController();

  final DatabaseService _dbService = DatabaseService();
  final MobileScannerController scannerController = MobileScannerController();
  final ImagePicker _picker = ImagePicker();

  File? _imageFile;
  bool _isLoading = false;

  String? _selectedSupplierName;
  String? _selectedCategoryName; // 3. Biến lưu danh mục được chọn

  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 25,
    );

    if (pickedFile != null) {
      File file = File(pickedFile.path);
      if (file.lengthSync() > 1000000) {
        Get.snackbar("Cảnh báo", "Ảnh quá lớn, vui lòng chọn ảnh khác",
            backgroundColor: Colors.orange);
      } else {
        setState(() => _imageFile = file);
      }
    }
  }

  // --- Logic Chọn Nhà Cung Cấp ---
  void _showSupplierPicker() async {
    final supplierList = await _dbService.suppliers.first;
    _showSupplierSelectionSheet(supplierList);
  }

  void _showSupplierSelectionSheet(List<Supplier> suppliers) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Chọn nhà cung cấp",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: const Icon(Icons.do_not_disturb_on_outlined,
                        color: Colors.grey),
                    title: const Text("Chưa có nhà cung cấp",
                        style: TextStyle(color: Colors.grey)),
                    onTap: () {
                      setState(() => _selectedSupplierName = null);
                      Get.back();
                    },
                  ),
                  const Divider(),
                  if (suppliers.isNotEmpty)
                    ...suppliers
                        .map((s) => ListTile(
                              leading: const Icon(Icons.business_outlined,
                                  color: Colors.purple),
                              title: Text(s.name),
                              onTap: () {
                                setState(() => _selectedSupplierName = s.name);
                                Get.back();
                              },
                            ))
                        .toList(),
                  ListTile(
                    leading: const Icon(Icons.add_circle_outline,
                        color: Color(0xFF2211C2)),
                    title: const Text("Thêm nhà cung cấp mới",
                        style: TextStyle(
                            color: Color(0xFF2211C2),
                            fontWeight: FontWeight.bold)),
                    onTap: () {
                      Get.back();
                      Get.to(() => const AddSupplierPage());
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- 4. Logic Chọn Danh Mục (MỚI) ---
  void _showCategoryPicker() async {
    final categoryList = await _dbService.categories.first;
    _showCategorySelectionSheet(categoryList);
  }

  void _showCategorySelectionSheet(List<Category> categories) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Chọn danh mục",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading:
                        const Icon(Icons.category_outlined, color: Colors.grey),
                    title: const Text("Chưa phân loại",
                        style: TextStyle(color: Colors.grey)),
                    onTap: () {
                      setState(() => _selectedCategoryName = null);
                      Get.back();
                    },
                  ),
                  const Divider(),
                  if (categories.isNotEmpty)
                    ...categories
                        .map((c) => ListTile(
                              leading: const Icon(Icons.label_important_outline,
                                  color: Colors.blue),
                              title: Text(c.name),
                              onTap: () {
                                setState(() => _selectedCategoryName = c.name);
                                Get.back();
                              },
                            ))
                        .toList(),
                  ListTile(
                    leading: const Icon(Icons.add_circle_outline,
                        color: Color(0xFF2211C2)),
                    title: const Text("Thêm danh mục mới",
                        style: TextStyle(
                            color: Color(0xFF2211C2),
                            fontWeight: FontWeight.bold)),
                    onTap: () {
                      Get.back();
                      Get.to(() => const AddCategoryPage());
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Logic Quét mã ---
  void _showScanOptions() {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
        child: Wrap(
          children: [
            const Center(
                child: Text("Quét mã vạch sản phẩm",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            const SizedBox(height: 30),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined,
                  color: Color(0xFF2211C2)),
              title: const Text("Quét bằng Camera"),
              onTap: () {
                Get.back();
                _openCameraScanner();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined,
                  color: Color(0xFF2211C2)),
              title: const Text("Chọn từ thư viện ảnh"),
              onTap: () {
                Get.back();
                _scanFromGallery();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openCameraScanner() {
    Get.to(() => Scaffold(
          appBar: AppBar(title: const Text("Quét SKU")),
          body: MobileScanner(
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                setState(() => _skuController.text = barcodes.first.rawValue!);
                Get.back();
                Get.snackbar("Thành công", "Đã nhận diện mã SKU");
              }
            },
          ),
        ));
  }

  void _scanFromGallery() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      final BarcodeCapture? capture =
          await scannerController.analyzeImage(image.path);
      if (capture != null && capture.barcodes.isNotEmpty) {
        setState(
            () => _skuController.text = capture.barcodes.first.rawValue ?? "");
        Get.snackbar("Thành công", "Đã nhận diện mã SKU");
      }
    }
  }

  void _handleSaveProduct() async {
    if (_nameController.text.isEmpty && _skuController.text.isEmpty) {
      Get.snackbar("Lỗi", "Vui lòng nhập Tên hoặc SKU");
      return;
    }
    if (_priceController.text.isEmpty) {
      Get.snackbar("Lỗi", "Vui lòng nhập giá");
      return;
    }

    setState(() => _isLoading = true);

    String? base64String;
    if (_imageFile != null) {
      base64String = base64Encode(_imageFile!.readAsBytesSync());
    }

    Product newProduct = Product(
      id: '',
      name: _nameController.text,
      sku: _skuController.text,
      price: double.tryParse(_priceController.text) ?? 0,
      stock: int.tryParse(_stockController.text) ?? 0,
      provider: _selectedSupplierName ?? "Chưa có nhà cung cấp",
      category: _selectedCategoryName ?? "Chưa phân loại", // 5. Lưu Category
      description: _descController.text,
      imageUrl: base64String,
    );

    try {
      await _dbService.addProduct(newProduct);
      Get.back();
      Get.snackbar("Thành công", "Đã thêm sản phẩm",
          backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar("Lỗi", "Không thể lưu: $e");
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
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: () => Get.back(),
                          child: const Row(children: [
                            Icon(Icons.arrow_back,
                                size: 20, color: Colors.black),
                          ]),
                        ),
                        IconButton(
                          onPressed: _showScanOptions,
                          icon: const Icon(Icons.qr_code_scanner_rounded,
                              size: 28, color: Color(0xFF2211C2)),
                        )
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Text("Thêm mới sản phẩm",
                        style: TextStyle(
                            fontSize: 26, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 25),
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        height: 150,
                        width: 150,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F0F5),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: _imageFile != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(30),
                                child:
                                    Image.file(_imageFile!, fit: BoxFit.cover))
                            : const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo_outlined,
                                      size: 40, color: Colors.grey),
                                  Text("Thêm hình ảnh",
                                      style: TextStyle(
                                          color: Colors.grey, fontSize: 12)),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    _buildSectionTitle("Thông tin quản lý"),
                    _buildInputGroup([
                      _buildTextField(_nameController, "Tên sản phẩm"),
                      _buildTextField(_skuController, "Mã SKU / Barcode"),
                      _buildTextField(_priceController, "Giá bán (vnđ)",
                          isNumber: true),
                      _buildTextField(_stockController, "Số lượng tồn kho",
                          isNumber: true),
                    ]),
                    const SizedBox(height: 25),
                    _buildSectionTitle("Thông tin chi tiết"),
                    _buildInputGroup([
                      // --- BỘ CHỌN DANH MỤC (MỚI) ---
                      GestureDetector(
                        onTap: _showCategoryPicker,
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 15),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(30)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedCategoryName ?? "Chọn danh mục",
                                style: TextStyle(
                                    fontSize: 16,
                                    color: _selectedCategoryName == null
                                        ? Colors.grey
                                        : Colors.black),
                              ),
                              const Icon(Icons.keyboard_arrow_down,
                                  color: Colors.grey),
                            ],
                          ),
                        ),
                      ),

                      // --- BỘ CHỌN NHÀ CUNG CẤP ---
                      GestureDetector(
                        onTap: _showSupplierPicker,
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 15),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(30)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedSupplierName ?? "Chọn nhà cung cấp",
                                style: TextStyle(
                                    fontSize: 16,
                                    color: _selectedSupplierName == null
                                        ? Colors.grey
                                        : Colors.black),
                              ),
                              const Icon(Icons.keyboard_arrow_down,
                                  color: Colors.grey),
                            ],
                          ),
                        ),
                      ),

                      _buildTextField(_descController, "Mô tả sản phẩm",
                          maxLines: 3),
                    ]),
                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        onPressed: _handleSaveProduct,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2211C2),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30)),
                        ),
                        child: const Text("Thêm mới sản phẩm",
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
            padding: const EdgeInsets.only(left: 5, bottom: 10),
            child: Text(title,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w500))));
  }

  Widget _buildInputGroup(List<Widget> children) {
    return Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
            color: const Color(0xFFF2F0F5),
            borderRadius: BorderRadius.circular(25)),
        child: Column(children: children));
  }

  Widget _buildTextField(TextEditingController controller, String hint,
      {bool isNumber = false, int maxLines = 1}) {
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: TextField(
          controller: controller,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            fillColor: Colors.white,
            filled: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none),
          ),
        ));
  }
}
