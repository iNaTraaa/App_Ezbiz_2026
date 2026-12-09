import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/core/utils/currency_format.dart';
import 'package:ezbiz/modules/fnb/menu/models/food_item_model.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/menu/views/edit_food_item_page.dart';

class FoodItemDetailPage extends StatefulWidget {
  final FoodItem item;

  const FoodItemDetailPage({super.key, required this.item});

  @override
  State<FoodItemDetailPage> createState() => _FoodItemDetailPageState();
}

class _FoodItemDetailPageState extends State<FoodItemDetailPage> {
  late FoodItem _currentItem;
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  void initState() {
    super.initState();
    _currentItem = widget.item;
  }

  String _formatCurrency(double amount) {
    return CurrencyFormat.format(amount);
  }

  // Điều hướng sang trang chỉnh sửa món ăn riêng biệt (tương tự như bên edit_product)
  Future<void> _navigateToEditPage() async {
    final result = await Get.to(() => EditFoodItemPage(item: _currentItem));
    if (result == "deleted") {
      // Đã bị xóa từ trang edit, quay lại danh sách món ăn
      Get.back();
    } else if (result != null && result is FoodItem) {
      // Cập nhật lại món ăn mới nhất vừa lưu
      setState(() {
        _currentItem = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
          IconButton(
            icon: Icon(Icons.edit_outlined, color: primaryColor),
            tooltip: "Chỉnh sửa món ăn",
            onPressed: _navigateToEditPage,
          ),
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
                    // Nhãn Phân loại
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _currentItem.category.isEmpty
                            ? "Chưa phân loại"
                            : _currentItem.category,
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
                                      color: isAvailable
                                          ? Colors.green
                                          : Colors.red,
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
                            fontSize: 15, color: Colors.grey[800], height: 1.6),
                      ),
                    ),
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
