import 'dart:io';
import 'package:ezbiz/core/services/upload_service.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/category/views/add_category_page.dart';
import 'package:ezbiz/modules/supplier/views/add_supplier_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/supplier/controllers/supplier_controller.dart';
import 'package:ezbiz/modules/category/controllers/category_controller.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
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

  final ProductController _productController = Get.find<ProductController>();
  final SupplierController _supplierController = SupplierController();
  final CategoryController _categoryController = CategoryController();
  final MobileScannerController scannerController = MobileScannerController();
  final ImagePicker _picker = ImagePicker();

  File? _newImageFile;
  bool _isLoading = false;
  final Color primaryColor = const Color(0xFF2211C2);

  String? _selectedSupplierName;
  String? _selectedCategoryName;

  String _formatNumber(dynamic number) {
    if (number == null) return "";
    final formatter = NumberFormat("#,###", "vi_VN");
    return formatter.format(number).replaceAll(",", ".");
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.product.name);
    _skuController = TextEditingController(text: widget.product.sku);
    _priceController =
        TextEditingController(text: _formatNumber(widget.product.price));
    _stockController =
        TextEditingController(text: _formatNumber(widget.product.stock));
    _descController = TextEditingController(text: widget.product.description);

    _selectedSupplierName = widget.product.provider == "Chưa có nhà cung cấp"
        ? null
        : widget.product.provider;
    _selectedCategoryName = widget.product.category == "Chưa phân loại"
        ? null
        : widget.product.category;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _descController.dispose();
    scannerController.dispose();
    super.dispose();
  }

  // --- PICKERS (Supplier & Category) ---
  void _showSupplierPicker() async {
    final supplierList = await _supplierController.suppliers.first;
    _showPickerSheet(
        "Chọn nhà cung cấp", supplierList.map((s) => s.name).toList(), (val) {
      setState(() => _selectedSupplierName = val);
    }, Icons.storefront_outlined, () => Get.to(() => const AddSupplierPage()));
  }

  void _showCategoryPicker() async {
    final categoryList = await _categoryController.categories.first;
    _showPickerSheet("Chọn danh mục", categoryList.map((c) => c.name).toList(),
        (val) {
      setState(() => _selectedCategoryName = val);
    }, Icons.category_outlined, () => Get.to(() => const AddCategoryPage()));
  }

  void _showPickerSheet(String title, List<String> items,
      Function(String?) onSelect, IconData icon, VoidCallback onAddNew) {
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
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  _buildPickerTile("Mặc định / Chưa chọn",
                      Icons.do_not_disturb_on_outlined, Colors.grey, () {
                    onSelect(null);
                    Get.back();
                  }),
                  ...items.map(
                      (item) => _buildPickerTile(item, icon, primaryColor, () {
                            onSelect(item);
                            Get.back();
                          })),
                  const Divider(),
                  _buildPickerTile(
                      "Thêm mới", Icons.add_circle_outline, Colors.orange, () {
                    Get.back();
                    onAddNew();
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

  Widget _buildPickerTile(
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

  // --- LOGIC XỬ LÝ HÌNH ẢNH (MỚI) ---
  Future<void> _getImage(ImageSource source) async {
    final XFile? pickedFile = await _picker.pickImage(
        source: source, maxWidth: 800, imageQuality: 50);
    if (pickedFile != null) {
      setState(() => _newImageFile = File(pickedFile.path));
    }
  }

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
            const Text("Chọn hình ảnh sản phẩm",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(),
            _buildPickerTile(
                "Chụp ảnh mới", Icons.camera_alt_outlined, primaryColor, () {
              Get.back();
              _getImage(ImageSource.camera);
            }),
            _buildPickerTile(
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

  void _handleDeleteProduct() {
    Get.defaultDialog(
      title: "Xác nhận xóa",
      titleStyle: const TextStyle(fontWeight: FontWeight.bold),
      middleText:
          "Dữ liệu sản phẩm '${widget.product.name}' sẽ bị xóa vĩnh viễn.",
      textConfirm: "Xóa ngay",
      textCancel: "Hủy",
      confirmTextColor: Colors.white,
      buttonColor: Colors.redAccent,
      onConfirm: () async {
        Get.back();
        setState(() => _isLoading = true);
        final success = await _productController.deleteProduct(widget.product.id);
        setState(() => _isLoading = false);
        if (success) {
          Get.close(2);
          Get.snackbar("Thành công", "Đã xóa sản phẩm khỏi kho",
              backgroundColor: Colors.green, colorText: Colors.white);
        } else {
          Get.snackbar("Thất bại", "Không thể xóa sản phẩm. Vui lòng thử lại.",
              backgroundColor: Colors.redAccent, colorText: Colors.white);
        }
      },
    );
  }

  void _handleUpdateProduct() async {
    if (_nameController.text.isEmpty && _skuController.text.isEmpty) {
      Get.snackbar("Lỗi", "Vui lòng điền Tên hoặc SKU",
          backgroundColor: Colors.orange, colorText: Colors.white);
      return;
    }

    final sku = _skuController.text.trim();
    if (sku.isNotEmpty) {
      final isUnique = await _productController.isSkuUnique(sku,
          excludeProductId: widget.product.id);
      if (!isUnique) {
        Get.snackbar("Lỗi", "Mã SKU đã tồn tại, vui lòng nhập mã khác!",
            backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }
    }

    setState(() => _isLoading = true);
    String? finalImageUrl = widget.product.imageUrl;

    if (_newImageFile != null) {
      finalImageUrl = await UploadService.uploadImage(_newImageFile!);
      if (finalImageUrl == null) {
        Get.snackbar("Lỗi", "Không thể tải ảnh mới lên server",
            backgroundColor: Colors.red, colorText: Colors.white);
        setState(() => _isLoading = false);
        return;
      }
    }

    double price =
        double.tryParse(_priceController.text.replaceAll('.', '')) ?? 0;
    int stock = int.tryParse(_stockController.text.replaceAll('.', '')) ?? 0;

    Product updatedProduct = Product(
      id: widget.product.id,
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
      await _productController.updateProduct(updatedProduct);
      Get.back(result: updatedProduct);
      Get.snackbar("Thành công", "Đã cập nhật thông tin sản phẩm",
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
      appBar: AppBar(
        title: const Text("Chỉnh sửa sản phẩm",
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                size: 20, color: Colors.black),
            onPressed: () => Get.back()),
      ),
      body: Stack(
        children: [
          _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFF2211C2)))
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 150),
                  child: Column(
                    children: [
                      Center(
                        child: GestureDetector(
                          onTap:
                              _showImageSourceSheet, // CẬP NHẬT: Gọi menu chọn nguồn ảnh
                          child: Stack(
                            children: [
                              Container(
                                height: 140,
                                width: 140,
                                decoration: BoxDecoration(
                                    color: Colors.grey[100],
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: primaryColor.withOpacity(0.1),
                                        width: 4)),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(70),
                                  child: _newImageFile != null
                                      ? Image.file(_newImageFile!,
                                          fit: BoxFit.cover)
                                      : DisplayImage(
                                          imageUrl: widget.product.imageUrl,
                                          width: 140,
                                          height: 140),
                                ),
                              ),
                              Positioned(
                                bottom: 4,
                                right: 4,
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                      color: primaryColor,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.white, width: 2)),
                                  child: const Icon(Icons.camera_alt_outlined,
                                      color: Colors.white, size: 20),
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
                        value: _selectedCategoryName ?? "Chưa phân loại",
                        icon: Icons.category_outlined,
                        onTap: _showCategoryPicker,
                      ),
                      _buildDropdownSelector(
                        label: "Nhà cung cấp",
                        value: _selectedSupplierName ?? "Chưa có nhà cung cấp",
                        icon: Icons.storefront_outlined,
                        onTap: _showSupplierPicker,
                      ),
                      _buildField(_descController, "Mô tả chi tiết",
                          Icons.description_outlined,
                          maxLines: 3),
                    ],
                  ),
                ),
          if (!_isLoading)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 30),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -5))
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        onPressed: _handleUpdateProduct,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18)),
                            elevation: 0),
                        child: const Text("LƯU THAY ĐỔI",
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: _handleDeleteProduct,
                        label: const Text("XÓA SẢN PHẨM",
                            style: TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                              color: Colors.redAccent, width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
        ],
      ),
    );
  }

  Widget _buildField(
      TextEditingController controller, String label, IconData icon,
      {bool isNumber = false, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: TextField(
        controller: controller,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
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
          suffixText: isNumber ? (label.contains("Giá") ? "VNĐ" : null) : null,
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
                      style: const TextStyle(
                          color: Colors.black,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            Icon(Icons.unfold_more_rounded, color: primaryColor),
          ],
        ),
      ),
    );
  }
}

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
