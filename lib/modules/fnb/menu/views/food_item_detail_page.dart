import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/core/utils/currency_format.dart';
import 'package:ezbiz/core/utils/formatter.dart';
import 'package:ezbiz/modules/fnb/menu/models/food_item_model.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';

class FoodItemDetailPage extends StatefulWidget {
  final FoodItem item;

  const FoodItemDetailPage({super.key, required this.item});

  @override
  State<FoodItemDetailPage> createState() => _FoodItemDetailPageState();
}

class _FoodItemDetailPageState extends State<FoodItemDetailPage> {
  late FoodItem _currentItem;
  final Color primaryColor = const Color(0xFF2211C2);

  // Thêm các biến quản lý chế độ chỉnh sửa
  bool _isEditing = false;
  File? _newImageFile;
  late TextEditingController _nameController;
  late TextEditingController _priceController;
  late TextEditingController _categoryController;
  late TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    _currentItem = widget.item;
    // Khởi tạo các controller chứa dữ liệu
    _nameController = TextEditingController(text: _currentItem.name);
    _priceController =
        TextEditingController(text: Formatter.format(_currentItem.price));
    _categoryController = TextEditingController(text: _currentItem.category);
    _descriptionController =
        TextEditingController(text: _currentItem.description);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _categoryController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _formatCurrency(double amount) {
    return CurrencyFormat.format(amount);
  }

  // Chọn ảnh từ camera hoặc thư viện
  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await ImagePicker().pickImage(
        source: source,
        maxWidth: 800,
        imageQuality: 75,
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

  // Hiển thị menu chọn nguồn ảnh
  void _showImageSourceSheet() {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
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
                child: Icon(Icons.photo_library_outlined, color: primaryColor),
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
    );
  }

  // Hủy chế độ chỉnh sửa và khôi phục dữ liệu ban đầu
  void _cancelEditing() {
    setState(() {
      _isEditing = false;
      _newImageFile = null;
      _nameController.text = _currentItem.name;
      _priceController.text = Formatter.format(_currentItem.price);
      _categoryController.text = _currentItem.category;
      _descriptionController.text = _currentItem.description;
    });
  }

  // Phương thức lưu thông tin thay đổi lên Backend
  void _saveChanges() async {
    final name = _nameController.text.trim();
    final priceStr = _priceController.text.trim();
    final category = _categoryController.text.trim();
    final description = _descriptionController.text.trim();

    if (name.isEmpty || priceStr.isEmpty || category.isEmpty) {
      Get.snackbar(
        "Lỗi nhập liệu",
        "Vui lòng điền đầy đủ Tên, Giá bán và Danh mục món ăn!",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      return;
    }

    final cleanPriceStr = priceStr.replaceAll(RegExp(r'[^0-9]'), '');
    final price = double.tryParse(cleanPriceStr) ?? 0.0;
    final FoodItemController controller = Get.find<FoodItemController>();

    final updated = await controller.updateFoodItemData(
      _currentItem,
      name,
      price,
      category,
      description,
      newImageFile: _newImageFile,
    );
    if (updated != null) {
      setState(() {
        _currentItem = updated;
        _priceController.text = Formatter.format(updated.price);
        _newImageFile = null;
        _isEditing = false;
      });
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
  }

  // Hộp thoại xác nhận xóa món ăn khỏi thực đơn
  void _confirmDeleteFoodItem(
      BuildContext context, FoodItem item, FoodItemController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Xác nhận xoá"),
        content:
            Text("Bạn có chắc chắn muốn xoá món '${item.name}' khỏi thực đơn?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(context); // Đóng hộp thoại
              final success = await controller.deleteFoodItemDirectly(item);
              if (success) {
                Get.back(); // Quay trở lại màn hình thực đơn chính
              }
            },
            child: const Text("Xoá", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final FoodItemController controller = Get.find<FoodItemController>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          "Chi tiết món ăn",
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
        actions: [
          // Nút Hủy khi đang chỉnh sửa
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.grey),
              tooltip: "Hủy",
              onPressed: _cancelEditing,
            ),
          // Nút Chỉnh sửa / Lưu
          IconButton(
            icon: Icon(
              _isEditing ? Icons.check_rounded : Icons.edit_rounded,
              color: _isEditing ? Colors.green : Colors.black,
            ),
            tooltip: _isEditing ? "Lưu" : "Chỉnh sửa",
            onPressed: () {
              if (_isEditing) {
                _saveChanges();
              } else {
                setState(() {
                  _isEditing = true;
                });
              }
            },
          )
        ],
      ),
      body: Obx(() {
        final isAvailable = _currentItem.isAvailable.value;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- PHẦN 1: HÌNH ẢNH MÓN ĂN ---
              Container(
                width: double.infinity,
                height: 300,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(40),
                    bottomRight: Radius.circular(40),
                  ),
                ),
                child: Center(
                  child: Hero(
                    tag: _currentItem.id,
                    child: GestureDetector(
                      onTap: _isEditing ? _showImageSourceSheet : null,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(30),
                              child: _newImageFile != null
                                  ? Image.file(
                                      _newImageFile!,
                                      width: 250,
                                      height: 250,
                                      fit: BoxFit.cover,
                                    )
                                  : (_currentItem.imageUrl != null &&
                                          _currentItem.imageUrl!.isNotEmpty
                                      ? Image.network(
                                          _currentItem.imageUrl!.startsWith('http')
                                              ? _currentItem.imageUrl!
                                              : "${AppConfig.baseUrl}${_currentItem.imageUrl!}",
                                          width: 250,
                                          height: 250,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, _, __) => Container(
                                            width: 250,
                                            height: 250,
                                            color: Colors.grey.shade100,
                                            child: Icon(Icons.restaurant,
                                                color: Colors.grey.shade400, size: 80),
                                          ),
                                        )
                                      : Container(
                                          width: 250,
                                          height: 250,
                                          color: Colors.grey.shade100,
                                          child: Icon(Icons.restaurant,
                                              color: Colors.grey.shade400, size: 80),
                                        )),
                            ),
                          ),

                          // Huy hiệu nút Đổi ảnh khi ở chế độ chỉnh sửa
                          if (_isEditing) ...[
                            // Positioned(
                            //   bottom: 25,
                            //   right: 25,
                            //   child: Container(
                            //     padding: const EdgeInsets.all(10),
                            //     decoration: BoxDecoration(
                            //       color: primaryColor,
                            //       shape: BoxShape.circle,
                            //       boxShadow: const [
                            //         BoxShadow(
                            //           color: Colors.black26,
                            //           blurRadius: 8,
                            //           offset: Offset(0, 3),
                            //         ),
                            //       ],
                            //     ),
                            //     // child: const Icon(
                            //     //   Icons.camera_alt_rounded,
                            //     //   color: Colors.white,
                            //     //   size: 20,
                            //     // ),
                            //   ),
                            // ),
                            Positioned(
                              bottom: 28,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.65),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.photo_camera_outlined,
                                        color: Colors.white, size: 14),
                                    SizedBox(width: 6),
                                    Text(
                                      "Chạm để đổi ảnh",
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nhãn Phân loại (Dạng input khi đang edit)
                    if (_isEditing) ...[
                      TextField(
                        controller: _categoryController,
                        decoration: InputDecoration(
                          labelText: "Danh mục",
                          labelStyle: TextStyle(
                              color: primaryColor, fontWeight: FontWeight.bold),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: primaryColor, width: 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: "Tên món ăn",
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: primaryColor, width: 2),
                          ),
                        ),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          Formatter(),
                        ],
                        decoration: InputDecoration(
                          labelText: "Giá bán",
                          suffixText: "đ",
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: primaryColor, width: 2),
                          ),
                        ),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _currentItem.category,
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Tên món ăn & Giá bán
                      Text(
                        _currentItem.name,
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _formatCurrency(_currentItem.price),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade800,
                        ),
                      ),
                    ],

                    const SizedBox(height: 25),
                    const Divider(color: Colors.black12),
                    const SizedBox(height: 25),

                    // Thay đổi trạng thái bán trực quan trên trang chi tiết để bật tắt phục vụ nhanh
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border:
                            Border.all(color: Colors.black.withOpacity(0.03)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: primaryColor.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.flash_on_outlined,
                                    color: primaryColor, size: 22),
                              ),
                              const SizedBox(width: 15),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Trạng thái bán",
                                    style: TextStyle(
                                        color: Colors.grey[600], fontSize: 12),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isAvailable ? "Còn phục vụ" : "Tạm hết món",
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: isAvailable ? Colors.green : Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          GestureDetector(
                            onTap: () {
                              Get.find<FoodItemController>()
                                  .toggleAvailability(_currentItem);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 50,
                              height: 28,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(15),
                                color: isAvailable
                                    ? Colors.green
                                    : Colors.grey.shade300,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2),
                              alignment: isAvailable
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black12,
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 35),

                    // --- PHẦN 3: MÔ TẢ CHI TIẾT ---
                    const Text(
                      "Mô tả món ăn",
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    if (_isEditing) ...[
                      TextField(
                        controller: _descriptionController,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: "Nhập mô tả chi tiết của món ăn...",
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: primaryColor, width: 2),
                          ),
                        ),
                      ),
                    ] else ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.02),
                                blurRadius: 10),
                          ],
                        ),
                        child: Text(
                          _currentItem.description.isEmpty
                              ? "Món ăn này hiện chưa có mô tả chi tiết từ nhà hàng."
                              : _currentItem.description,
                          style: TextStyle(
                              fontSize: 15,
                              color: Colors.grey[800],
                              height: 1.6),
                        ),
                      ),
                    ],

                    // --- PHẦN 4: NÚT XÓA MÓN ĂN (HIỂN THỊ KHI ĐANG EDIT Ở CUỐI TRANG) ---
                    if (_isEditing) ...[
                      const SizedBox(height: 40),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15)),
                            elevation: 0,
                          ),
                          onPressed: () => _confirmDeleteFoodItem(
                              context, _currentItem, controller),
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.white),
                          label: const Text(
                            "Xóa Món Này",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
