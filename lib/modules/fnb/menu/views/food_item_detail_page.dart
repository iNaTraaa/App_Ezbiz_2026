import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/core/constants/app_config.dart';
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
        TextEditingController(text: _currentItem.price.toStringAsFixed(0));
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
    return NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(amount);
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

    final price = double.tryParse(priceStr) ?? 0.0;
    final FoodItemController controller = Get.find<FoodItemController>();

    final updated = await controller.updateFoodItemData(
        _currentItem, name, price, category, description);
    if (updated != null) {
      setState(() {
        _currentItem = updated;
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
          // Nút chỉnh sửa / Lưu động
          IconButton(
            icon: Icon(
              _isEditing ? Icons.check_rounded : Icons.edit_rounded,
              color: _isEditing ? Colors.green : Colors.black,
            ),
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
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: _currentItem.imageUrl != null &&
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
                              ),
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
                        decoration: InputDecoration(
                          labelText: "Giá bán (đ)",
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
