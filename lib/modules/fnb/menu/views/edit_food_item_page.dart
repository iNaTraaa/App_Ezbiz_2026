import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/core/utils/formatter.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/menu/models/food_item_model.dart';

class EditFoodItemPage extends StatefulWidget {
  final FoodItem item;

  const EditFoodItemPage({super.key, required this.item});

  @override
  State<EditFoodItemPage> createState() => _EditFoodItemPageState();
}

class _EditFoodItemPageState extends State<EditFoodItemPage> {
  late TextEditingController _nameController;
  late TextEditingController _priceController;
  late TextEditingController _descriptionController;

  final FoodItemController _foodItemController = Get.find<FoodItemController>();
  final ImagePicker _picker = ImagePicker();

  String? _selectedCategory;
  File? _newImageFile;
  bool _isLoading = false;
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.item.name);
    _priceController =
        TextEditingController(text: Formatter.format(widget.item.price));
    _descriptionController =
        TextEditingController(text: widget.item.description);

    _selectedCategory =
        widget.item.category.isEmpty || widget.item.category == "Chưa phân loại"
            ? null
            : widget.item.category;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // --- HÌNH ẢNH (Camera & Gallery) ---
  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        imageQuality: 80,
      );
      if (pickedFile != null) {
        setState(() {
          _newImageFile = File(pickedFile.path);
        });
      }
    } catch (e) {
      Get.snackbar(
        "Lỗi chọn ảnh",
        "Không thể chọn ảnh: $e",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    }
  }

  void _showImagePickerSheet() {
    Get.bottomSheet(
      Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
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
                "Chọn hình ảnh món ăn",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.camera_alt_outlined, color: primaryColor),
                ),
                title: const Text("Chụp ảnh mới"),
                onTap: () {
                  Get.back();
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child:
                      Icon(Icons.photo_library_outlined, color: primaryColor),
                ),
                title: const Text("Chọn từ thư viện"),
                onTap: () {
                  Get.back();
                  _pickImage(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  // --- BOTTOM SHEET CHỌN DANH MỤC (Tương tự edit_product.dart) ---
  void _showCategoryPicker() {
    final categories =
        _foodItemController.categories.where((cat) => cat != "Tất cả").toList();

    Get.bottomSheet(
      Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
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
                "Chọn danh mục món ăn",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _buildPickerTile(
                      "Mặc định / Chưa phân loại",
                      Icons.do_not_disturb_on_outlined,
                      Colors.grey,
                      () {
                        setState(() => _selectedCategory = null);
                        Get.back();
                      },
                    ),
                    ...categories.map(
                      (item) => _buildPickerTile(
                        item,
                        Icons.restaurant_menu_outlined,
                        primaryColor,
                        () {
                          setState(() => _selectedCategory = item);
                          Get.back();
                        },
                      ),
                    ),
                    const Divider(),
                    _buildPickerTile(
                      "Thêm danh mục mới",
                      Icons.add_circle_outline,
                      Colors.orange,
                      () {
                        Get.back();
                        _showCreateNewCategoryDialog();
                      },
                      isAction: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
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
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isAction ? color : Colors.black87,
          fontWeight: isAction ? FontWeight.bold : FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }

  void _showCreateNewCategoryDialog() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Thêm danh mục mới",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: textController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: "Tên danh mục (ví dụ: Món nướng, Tráng miệng...)",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Hủy"),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () async {
                      final name = textController.text.trim();
                      if (name.isNotEmpty) {
                        Navigator.pop(context);
                        final success =
                            await _foodItemController.addCategory(name);
                        if (success) {
                          setState(() {
                            _selectedCategory = name;
                          });
                          Get.snackbar(
                            "Thành công",
                            "Đã tạo danh mục '$name'",
                            backgroundColor: Colors.green,
                            colorText: Colors.white,
                            margin: const EdgeInsets.all(15),
                          );
                        } else {
                          Get.snackbar(
                            "Thất bại",
                            "Không thể tạo danh mục. Trùng tên hoặc lỗi kết nối!",
                            backgroundColor: Colors.red,
                            colorText: Colors.white,
                            margin: const EdgeInsets.all(15),
                          );
                        }
                      }
                    },
                    child: const Text("Thêm",
                        style: TextStyle(color: Colors.white)),
                  )
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  // --- XỬ LÝ LƯU THAY ĐỔI ---
  Future<void> _handleUpdateFoodItem() async {
    final name = _nameController.text.trim();
    final priceStr = _priceController.text.trim();
    final category = _selectedCategory ?? "Chưa phân loại";
    final description = _descriptionController.text.trim();

    if (name.isEmpty) {
      Get.snackbar(
        "Lỗi nhập liệu",
        "Vui lòng nhập tên món ăn!",
        backgroundColor: Colors.orange,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      return;
    }

    final cleanPriceStr = priceStr.replaceAll(RegExp(r'[^0-9]'), '');
    final price = double.tryParse(cleanPriceStr) ?? 0.0;

    setState(() => _isLoading = true);

    try {
      final updated = await _foodItemController.updateFoodItemData(
        widget.item,
        name,
        price,
        category,
        description,
        newImageFile: _newImageFile,
      );

      if (updated != null) {
        Get.back(result: updated);
        Get.snackbar(
          "Thành công",
          "Đã cập nhật thông tin món ăn thành công",
          backgroundColor: Colors.green,
          colorText: Colors.white,
          margin: const EdgeInsets.all(15),
        );
      } else {
        Get.snackbar(
          "Thất bại",
          "Không thể cập nhật thông tin món ăn. Vui lòng thử lại!",
          backgroundColor: Colors.red,
          colorText: Colors.white,
          margin: const EdgeInsets.all(15),
        );
      }
    } catch (e) {
      Get.snackbar("Lỗi", "Đã xảy ra sự cố: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // --- XÁC NHẬN XÓA MÓN ĂN ---
  void _handleDeleteFoodItem() {
    Get.defaultDialog(
      title: "Xác nhận xóa",
      titleStyle: const TextStyle(fontWeight: FontWeight.bold),
      middleText:
          "Món '${widget.item.name}' sẽ bị xóa vĩnh viễn khỏi thực đơn.",
      textConfirm: "Xóa ngay",
      textCancel: "Hủy",
      confirmTextColor: Colors.white,
      buttonColor: Colors.redAccent,
      onConfirm: () async {
        Get.back(); // Đóng dialog
        setState(() => _isLoading = true);
        final success =
            await _foodItemController.deleteFoodItemDirectly(widget.item);
        setState(() => _isLoading = false);
        if (success) {
          Get.back(result: "deleted");
          Get.snackbar(
            "Thành công",
            "Đã xóa món ăn khỏi thực đơn",
            backgroundColor: Colors.green,
            colorText: Colors.white,
            margin: const EdgeInsets.all(15),
          );
        } else {
          Get.snackbar(
            "Thất bại",
            "Không thể xóa món ăn. Vui lòng thử lại.",
            backgroundColor: Colors.redAccent,
            colorText: Colors.white,
            margin: const EdgeInsets.all(15),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = _newImageFile != null ||
        (widget.item.imageUrl != null && widget.item.imageUrl!.isNotEmpty);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Chỉnh sửa món ăn",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.black, size: 20),
          onPressed: () => Get.back(),
        ),
      ),
      body: Stack(
        children: [
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 160),
                  child: Column(
                    children: [
                      // --- CHỌN HÌNH ẢNH MÓN ĂN ---
                      GestureDetector(
                        onTap: _showImagePickerSheet,
                        child: Center(
                          child: Stack(
                            children: [
                              Container(
                                width: 140,
                                height: 140,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF2F0F5),
                                  borderRadius: BorderRadius.circular(25),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.04),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    )
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(25),
                                  child: _newImageFile != null
                                      ? Image.file(
                                          _newImageFile!,
                                          width: 140,
                                          height: 140,
                                          fit: BoxFit.cover,
                                        )
                                      : (widget.item.imageUrl != null &&
                                              widget.item.imageUrl!.isNotEmpty
                                          ? Image.network(
                                              widget.item.imageUrl!
                                                      .startsWith('http')
                                                  ? widget.item.imageUrl!
                                                  : "${AppConfig.baseUrl}${widget.item.imageUrl!}",
                                              width: 140,
                                              height: 140,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  Icon(Icons.restaurant,
                                                      size: 50,
                                                      color:
                                                          Colors.grey.shade400),
                                            )
                                          : Icon(Icons.restaurant,
                                              size: 50,
                                              color: Colors.grey.shade400)),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: primaryColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(Icons.camera_alt,
                                      color: Colors.white, size: 18),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Text(
                      //   hasImage ? "Chạm vào ảnh để đổi" : "Thêm ảnh món ăn",
                      //   style: TextStyle(
                      //       color: Colors.grey.shade600, fontSize: 13),
                      // ),
                      const SizedBox(height: 25),

                      // --- FORM NHẬP THÔNG TIN ---
                      _buildField(
                        _nameController,
                        "Tên món ăn",
                        Icons.fastfood_outlined,
                      ),
                      _buildField(
                        _priceController,
                        "Giá bán",
                        Icons.payments_outlined,
                        isNumber: true,
                      ),
                      _buildDropdownSelector(
                        label: "Danh mục món ăn",
                        value: _selectedCategory ?? "Chưa phân loại",
                        icon: Icons.category_outlined,
                        onTap: _showCategoryPicker,
                      ),
                      _buildField(
                        _descriptionController,
                        "Mô tả chi tiết",
                        Icons.description_outlined,
                        maxLines: 4,
                      ),
                    ],
                  ),
                ),

          // --- BOTTOM BUTTONS: LƯU & XÓA ---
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
                      offset: const Offset(0, -5),
                    )
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _handleUpdateFoodItem,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          "LƯU THAY ĐỔI",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _handleDeleteFoodItem,
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent, size: 20),
                        label: const Text(
                          "XÓA MÓN ĂN",
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                              color: Colors.redAccent, width: 1.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildField(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool isNumber = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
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
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide(color: primaryColor.withOpacity(0.5)),
          ),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          suffixText: isNumber ? "đ" : null,
        ),
      ),
    );
  }

  Widget _buildDropdownSelector({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F0F5),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.grey[600], size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_drop_down, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
