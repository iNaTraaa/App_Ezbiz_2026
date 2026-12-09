import 'dart:io';
import 'package:ezbiz/core/services/upload_service.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/supplier/models/supplier_model.dart';
import 'package:ezbiz/modules/category/models/category_model.dart';
import 'package:ezbiz/modules/category/views/add_category_page.dart';
import 'package:ezbiz/modules/supplier/views/add_supplier_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/supplier/controllers/supplier_controller.dart';
import 'package:ezbiz/modules/category/controllers/category_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';

// Trang thêm sản phẩm mới vào kho - hỗ trợ quét mã vạch và chọn ảnh
class AddProductPage extends StatefulWidget {
  const AddProductPage({super.key});

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  // Các controller điều khiển ô nhập liệu
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _skuController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _stockController = TextEditingController();
  final TextEditingController _descController = TextEditingController();

  // Các controller xử lý logic với Firestore
  final ProductController _productController = Get.find<ProductController>();
  final SupplierController _supplierController = SupplierController();
  final CategoryController _categoryController = CategoryController();
  // Controller cho máy quét mã vạch
  final MobileScannerController scannerController = MobileScannerController();
  // Picker chọn ảnh
  final ImagePicker _picker = ImagePicker();

  // File ảnh sản phẩm đã chọn
  File? _imageFile;
  // Trạng thái đang tải
  bool _isLoading = false;
  // Màu tím chủ đạo
  final Color primaryColor = const Color(0xFF2211C2);

  // Tên nhà cung cấp đã chọn
  String? _selectedSupplierName;
  // Tên danh mục đã chọn
  String? _selectedCategoryName;

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _descController.dispose();
    super.dispose();
  }

  // Hàm thực hiện lấy ảnh từ nguồn được chọn
  Future<void> _getImage(ImageSource source) async {
    final XFile? pickedFile = await _picker.pickImage(
      source: source,
      maxWidth: 800,
      imageQuality: 50,
    );

    if (pickedFile != null) {
      File file = File(pickedFile.path);
      // Kiểm tra kích thước file không quá 1MB
      if (file.lengthSync() > 1000000) {
        Get.snackbar("Cảnh báo", "Ảnh quá lớn, vui lòng chọn ảnh khác",
            backgroundColor: Colors.orange, colorText: Colors.white);
      } else {
        setState(() => _imageFile = file);
      }
    }
  }

  // Hàm hiển thị lựa chọn: Camera hoặc Thư viện
  void _showImageSourceSheet() {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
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
            const Text("Chọn ảnh sản phẩm",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(),
            _buildPickerItem(
                "Chụp ảnh mới", Icons.camera_alt_outlined, primaryColor, () {
              Get.back();
              _getImage(ImageSource.camera);
            }),
            _buildPickerItem(
                "Chọn từ thư viện", Icons.photo_library_outlined, primaryColor,
                () {
              Get.back();
              _getImage(ImageSource.gallery);
            }),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // --- PICKERS (NHÀ CUNG CẤP & DANH MỤC) ---
  void _showSupplierPicker() async {
    final supplierList = await _supplierController.suppliers.first;
    _showSupplierSelectionSheet(supplierList);
  }

  void _showSupplierSelectionSheet(List<Supplier> suppliers) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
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
            const Text("Chọn nhà cung cấp",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  _buildPickerItem("Chưa có nhà cung cấp",
                      Icons.business_outlined, Colors.grey, () {
                    setState(() => _selectedSupplierName = null);
                    Get.back();
                  }),
                  ...suppliers.map((s) => _buildPickerItem(
                          s.name, Icons.storefront_outlined, primaryColor, () {
                        setState(() => _selectedSupplierName = s.name);
                        Get.back();
                      })),
                  const Divider(),
                  _buildPickerItem("Thêm nhà cung cấp mới",
                      Icons.add_circle_outline, Colors.orange, () {
                    Get.back();
                    Get.to(() => const AddSupplierPage());
                  }, isAction: true),
                ],
              ),
            ),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  void _showCategoryPicker() async {
    final categoryList = await _categoryController.categories.first;
    _showCategorySelectionSheet(categoryList);
  }

  void _showCategorySelectionSheet(List<Category> categories) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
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
            const Text("Chọn danh mục",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  _buildPickerItem(
                      "Chưa phân loại", Icons.category_outlined, Colors.grey,
                      () {
                    setState(() => _selectedCategoryName = null);
                    Get.back();
                  }),
                  ...categories.map((c) => _buildPickerItem(
                          c.name, Icons.label_important_outline, primaryColor,
                          () {
                        setState(() => _selectedCategoryName = c.name);
                        Get.back();
                      })),
                  const Divider(),
                  _buildPickerItem("Thêm danh mục mới",
                      Icons.add_circle_outline, Colors.orange, () {
                    Get.back();
                    Get.to(() => const AddCategoryPage());
                  }, isAction: true),
                ],
              ),
            ),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _buildPickerItem(
      String title, IconData icon, Color color, VoidCallback onTap,
      {bool isAction = false}) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title,
          style: TextStyle(
              color: isAction ? color : Colors.black,
              fontWeight: isAction ? FontWeight.bold : FontWeight.normal)),
      onTap: onTap,
    );
  }

  // Logic quét mã & lưu
  void _showScanOptions() {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
        child: Wrap(
          children: [
            const Center(
                child: Text("Quét mã vạch sản phẩm",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            const SizedBox(height: 40),
            ListTile(
              leading: Icon(Icons.camera_alt_outlined, color: primaryColor),
              title: const Text("Quét bằng Camera"),
              onTap: () {
                Get.back();
                _openCameraScanner();
              },
            ),
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: primaryColor),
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
                Get.snackbar("Thành công", "Đã nhận diện mã SKU",
                    backgroundColor: Colors.green, colorText: Colors.white);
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
        Get.snackbar("Thành công", "Đã nhận diện mã SKU",
            backgroundColor: Colors.green, colorText: Colors.white);
      }
    }
  }

  void _handleSaveProduct() async {
    if (_nameController.text.isEmpty && _skuController.text.isEmpty) {
      Get.snackbar("Lỗi", "Vui lòng nhập Tên hoặc SKU",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }
    if (_priceController.text.isEmpty) {
      Get.snackbar("Lỗi", "Vui lòng nhập giá bán",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }

    final sku = _skuController.text.trim();
    if (sku.isNotEmpty) {
      final isUnique = await _productController.isSkuUnique(sku);
      if (!isUnique) {
        Get.snackbar("Lỗi", "Mã SKU đã tồn tại, vui lòng nhập mã khác!",
            backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }
    }

    setState(() => _isLoading = true);

    String? finalImageUrl;
    if (_imageFile != null) {
      finalImageUrl = await UploadService.uploadImage(_imageFile!);
      if (finalImageUrl == null) {
        Get.snackbar("Lỗi", "Không thể tải ảnh sản phẩm lên server",
            backgroundColor: Colors.red, colorText: Colors.white);
        setState(() => _isLoading = false);
        return;
      }
    }

    double price =
        double.tryParse(_priceController.text.replaceAll('.', '')) ?? 0;
    int stock = int.tryParse(_stockController.text.replaceAll('.', '')) ?? 0;

    Product newProduct = Product(
      id: '',
      name: _nameController.text.trim(),
      sku: sku,
      price: price,
      stock: stock,
      provider: _selectedSupplierName ?? "Chưa có nhà cung cấp",
      category: _selectedCategoryName ?? "Chưa phân loại",
      description: _descController.text.trim(),
      imageUrl: finalImageUrl,
    );

    try {
      await _productController.addProduct(newProduct);
      Get.back();
      Get.snackbar("Thành công", "Đã thêm sản phẩm vào kho",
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
        title: const Text("Thêm Sản Phẩm",
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                size: 20, color: Colors.black),
            onPressed: () => Get.back()),
        actions: [
          IconButton(
            onPressed: _showScanOptions,
            icon: Icon(Icons.qr_code_scanner_rounded,
                size: 26, color: primaryColor),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 100),
                  child: Column(
                    children: [
                      // Avatar Picker cho Sản phẩm
                      Center(
                        child: GestureDetector(
                          onTap:
                              _showImageSourceSheet, // CẬP NHẬT: Gọi menu chọn nguồn ảnh
                          child: Stack(
                            children: [
                              Container(
                                height: 120,
                                width: 120,
                                decoration: BoxDecoration(
                                    color: Colors.grey[100],
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: primaryColor.withOpacity(0.1),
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
                                  child: const Icon(Icons.camera_alt,
                                      color: Colors.white, size: 16),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),

                      _buildField(_nameController, "Tên sản phẩm",
                          Icons.shopping_bag_outlined),
                      _buildField(_skuController, "Mã SKU / Barcode",
                          Icons.qr_code_2_rounded),
                      _buildField(_priceController, "Giá bán (VNĐ)",
                          Icons.payments_outlined,
                          isNumber: true),
                      _buildField(_stockController, "Số lượng tồn kho",
                          Icons.inventory_2_outlined,
                          isNumber: true),

                      _buildDropdownSelector(
                        label: "Danh mục sản phẩm",
                        value: _selectedCategoryName ?? "Chọn danh mục",
                        icon: Icons.category_outlined,
                        onTap: _showCategoryPicker,
                      ),

                      _buildDropdownSelector(
                        label: "Nhà cung cấp",
                        value: _selectedSupplierName ?? "Chọn nhà cung cấp",
                        icon: Icons.storefront_outlined,
                        onTap: _showSupplierPicker,
                      ),

                      _buildField(_descController, "Mô tả sản phẩm",
                          Icons.description_outlined,
                          maxLines: 3),
                    ],
                  ),
                ),
          if (!_isLoading)
            Positioned(
              bottom: 20,
              left: 24,
              right: 24,
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _handleSaveProduct,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      elevation: 4,
                      shadowColor: primaryColor.withOpacity(0.4),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18))),
                  child: const Text("Thêm Sản Phẩm",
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

  // Hàm hỗ trợ khác
  Widget _buildField(
      TextEditingController controller, String label, IconData icon,
      {bool isPhone = false, bool isNumber = false, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: TextField(
        controller: controller,
        keyboardType:
            isNumber || isPhone ? TextInputType.number : TextInputType.text,
        maxLines: maxLines,
        inputFormatters: isNumber
            ? [
                FilteringTextInputFormatter.digitsOnly,
                Formatter(),
              ]
            : [],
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

  Widget _buildDropdownSelector(
      {required String label,
      required String value,
      required IconData icon,
      required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
            color: const Color(0xFFF2F0F5),
            borderRadius: BorderRadius.circular(20)),
        child: Row(
          children: [
            Icon(icon, color: Colors.grey[600], size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(color: Colors.grey, fontSize: 11)),
                  Text(value,
                      style: TextStyle(
                          color: value.contains("Chọn")
                              ? Colors.grey
                              : Colors.black,
                          fontSize: 15,
                          fontWeight: value.contains("Chọn")
                              ? FontWeight.normal
                              : FontWeight.w600)),
                ],
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, color: primaryColor),
          ],
        ),
      ),
    );
  }
}

// Formatter định dạng số
class Formatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }
    String valueToFormat = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (valueToFormat.isEmpty) {
      return newValue.copyWith(text: '');
    }
    String newString = valueToFormat.replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.');
    return TextEditingValue(
      text: newString,
      selection: TextSelection.collapsed(offset: newString.length),
    );
  }
}
