import 'dart:convert';
import 'dart:io';
import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/models/supplier_model.dart';
import 'package:ezbiz/models/category_model.dart'; // Import model danh mục
import 'package:ezbiz/modules/category/views/add_category_page.dart';
import 'package:ezbiz/modules/supplier/views/add_supplier_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class EditProductPage extends StatefulWidget {
  final Product product;

  const EditProductPage({super.key, required this.product});

  @override
  State<EditProductPage> createState() => _EditProductPageState();
}

class _EditProductPageState extends State<EditProductPage> {
  late TextEditingController _nameController;
  late TextEditingController _skuController;
  late TextEditingController _priceController;
  late TextEditingController _stockController;
  late TextEditingController _descController;

  final DatabaseService _dbService = DatabaseService();
  final MobileScannerController scannerController = MobileScannerController();
  final ImagePicker _picker = ImagePicker();

  File? _newImageFile;
  bool _isLoading = false;

  // Biến lưu thông tin chọn (thay thế controller)
  String? _selectedSupplierName;
  String? _selectedCategoryName; // Biến mới cho danh mục

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.product.name);
    _skuController = TextEditingController(text: widget.product.sku);
    _priceController =
        TextEditingController(text: widget.product.price.toString());
    _stockController =
        TextEditingController(text: widget.product.stock.toString());
    _descController = TextEditingController(text: widget.product.description);

    // Gán giá trị hiện tại từ sản phẩm
    _selectedSupplierName = widget.product.provider == "Chưa có nhà cung cấp"
        ? null
        : widget.product.provider;

    _selectedCategoryName = widget.product.category == "Chưa phân loại"
        ? null
        : widget.product.category;
  }

  // --- 1. Logic Chọn Nhà Cung Cấp ---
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

  // --- 2. Logic Chọn Danh Mục (MỚI) ---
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

  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 25,
    );
    if (pickedFile != null) {
      setState(() => _newImageFile = File(pickedFile.path));
    }
  }

  void _handleDeleteProduct() {
    Get.defaultDialog(
      title: "Xác nhận xóa",
      middleText:
          "Bạn có chắc chắn muốn xóa sản phẩm '${widget.product.name}' không?",
      textConfirm: "Xóa ngay",
      textCancel: "Hủy",
      confirmTextColor: Colors.white,
      buttonColor: Colors.redAccent,
      onConfirm: () async {
        Get.back();
        setState(() => _isLoading = true);
        try {
          await _dbService.deleteProduct(widget.product.id);
          Get.close(2);
          Get.snackbar("Thành công", "Đã xóa sản phẩm",
              backgroundColor: Colors.black54, colorText: Colors.white);
        } catch (e) {
          Get.snackbar("Lỗi", "Không thể xóa: $e");
        } finally {
          setState(() => _isLoading = false);
        }
      },
    );
  }

  void _handleUpdateProduct() async {
    if (_nameController.text.isEmpty && _skuController.text.isEmpty) {
      Get.snackbar("Lỗi", "Vui lòng nhập tên hoặc SKU");
      return;
    }

    setState(() => _isLoading = true);
    String? finalImageUrl = widget.product.imageUrl;

    if (_newImageFile != null) {
      List<int> imageBytes = _newImageFile!.readAsBytesSync();
      finalImageUrl = base64Encode(imageBytes);
    }

    Product updatedProduct = Product(
      id: widget.product.id,
      name: _nameController.text,
      sku: _skuController.text,
      price: double.tryParse(_priceController.text) ?? 0,
      stock: int.tryParse(_stockController.text) ?? 0,
      provider: _selectedSupplierName ?? "Chưa có nhà cung cấp",
      category: _selectedCategoryName ?? "Chưa phân loại", // Cập nhật Category
      description: _descController.text,
      imageUrl: finalImageUrl,
    );

    try {
      await _dbService.updateProduct(updatedProduct);
      Get.back();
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
                          child: const Row(
                            children: [
                              Icon(Icons.arrow_back,
                                  size: 22, color: Colors.black),
                            ],
                          ),
                        ),
                        const Text("Sửa sản phẩm",
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(width: 50),
                      ],
                    ),
                    const SizedBox(height: 30),
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        height: 180,
                        width: 180,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F0F5),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(30),
                          child: _newImageFile != null
                              ? Image.file(_newImageFile!, fit: BoxFit.cover)
                              : DisplayImage(
                                  imageUrl: widget.product.imageUrl,
                                  width: 180,
                                  height: 180),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    _buildSectionTitle("Thông tin cơ bản"),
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
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedCategoryName ?? "Chọn danh mục",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: _selectedCategoryName == null
                                      ? Colors.grey
                                      : Colors.black,
                                ),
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
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedSupplierName ?? "Chọn nhà cung cấp",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: _selectedSupplierName == null
                                      ? Colors.grey
                                      : Colors.black,
                                ),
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
                    const SizedBox(height: 30),
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        onPressed: _handleUpdateProduct,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30)),
                        ),
                        child: const Text("Lưu thay đổi",
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 15),
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: TextButton.icon(
                        onPressed: _handleDeleteProduct,
                        // icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        label: const Text("Xóa sản phẩm này",
                            style: TextStyle(
                                color: Colors.redAccent,
                                fontSize: 16,
                                fontWeight: FontWeight.w600)),
                        style: TextButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                            side: const BorderSide(
                                color: Colors.redAccent, width: 1),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
      ),
    );
  }

  // --- Widgets phụ trợ ---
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
