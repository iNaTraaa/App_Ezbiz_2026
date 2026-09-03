import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/table/controllers/fnb_table_controller.dart';
import 'package:ezbiz/modules/fnb/table/models/fnb_table_model.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:ezbiz/modules/fnb/checkout/views/order_confirmation_page.dart';

class DineInCheckoutPage extends StatefulWidget {
  const DineInCheckoutPage({super.key});

  @override
  State<DineInCheckoutPage> createState() => _DineInCheckoutPageState();
}

class _DineInCheckoutPageState extends State<DineInCheckoutPage> {
  final FoodItemController controller = Get.put(FoodItemController());

  final Color primaryColor = const Color(0xFF2211C2);
  final Color lightBgColor = const Color(0xFFF8F9FD);

  final RxString _selectedCategory = "Tất cả".obs;

  @override
  void initState() {
    super.initState();
    controller.servingMethod.value = "Tại bàn";
    controller.loadFnbCategoriesData();
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(amount);
  }

  // Bottom Sheet chi tiết giỏ hàng
  void _showCartBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Obx(() {
          final cartList = controller.selectedFoodItems;
          return Container(
            height: MediaQuery.of(context).size.height * 0.75,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(30),
                topRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 50,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Chi tiết đơn hàng",
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          controller.clearCart();
                          Navigator.pop(context);
                          Get.snackbar(
                            "Đã xóa",
                            "Đã làm trống giỏ hàng của ${controller.selectedTable.value}",
                            backgroundColor: Colors.grey[800],
                            colorText: Colors.white,
                            margin: const EdgeInsets.all(15),
                          );
                        },
                        icon: const Icon(Icons.delete_sweep,
                            color: Colors.redAccent, size: 20),
                        label: const Text("Xóa sạch",
                            style: TextStyle(color: Colors.redAccent)),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 24),
                Expanded(
                  child: cartList.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.shopping_basket_outlined,
                                  size: 70, color: Colors.grey[300]),
                              const SizedBox(height: 16),
                              Text("Giỏ hàng của bạn đang trống",
                                  style: TextStyle(color: Colors.grey[500])),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: cartList.length,
                          itemBuilder: (context, index) {
                            final entry = cartList[index];
                            final item = entry.key;
                            final qty = entry.value;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                    color: Colors.black.withOpacity(0.02)),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: DisplayImage(
                                      imageUrl: item.imageUrl,
                                      width: 50,
                                      height: 50,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: TextStyle(
                                              color: primaryColor,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _formatCurrency(item.price),
                                          style: TextStyle(
                                              color: Colors.orange[800],
                                              fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                            Icons.remove_circle_outline,
                                            color: Colors.redAccent),
                                        onPressed: () =>
                                            controller.removeFromCart(item),
                                      ),
                                       GestureDetector(
                                         onTap: () => _showUpdateQuantityDialog(context, item, qty),
                                         child: Padding(
                                           padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                           child: Text(
                                             "$qty",
                                             style: const TextStyle(
                                                 fontSize: 16,
                                                 fontWeight: FontWeight.bold),
                                           ),
                                         ),
                                       ),
                                      IconButton(
                                        icon: Icon(Icons.add_circle_outline,
                                            color: primaryColor),
                                        onPressed: () =>
                                            controller.addToCart(item),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Tổng số tiền",
                              style:
                                  TextStyle(fontSize: 15, color: Colors.grey)),
                          Text(
                            _formatCurrency(controller.totalCartAmount),
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: primaryColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15)),
                          ),
                          onPressed: cartList.isEmpty
                              ? null
                              : () {
                                  Navigator.pop(context);
                                  _confirmAndCheckout();
                                },
                          child: const Text(
                            "XÁC NHẬN ĐƠN HÀNG",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  // Điều hướng đến trang xác nhận gọi món
  void _confirmAndCheckout() {
    Get.to(() => const OrderConfirmationPage());
  }

  Widget _buildMergedTableInfoBanner() {
    if (!Get.isRegistered<FnbTableController>()) {
      return const SizedBox.shrink();
    }
    final tableController = Get.find<FnbTableController>();
    final selectedTable = controller.selectedTable.value;
    final matchingTable = tableController.tables.firstWhereOrNull(
        (t) => t.name == selectedTable || t.name == "Bàn $selectedTable");

    if (matchingTable == null) return const SizedBox.shrink();

    // Trường hợp 1: Bàn phụ ghép vào bàn chính
    if (matchingTable.parentTableId != null &&
        matchingTable.parentTableId!.isNotEmpty) {
      final orderCode = matchingTable.activeOrder?.orderCode;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: const Color(0xFFFFF3E0),
        child: Row(
          children: [
            const Icon(Icons.push_pin_rounded,
                color: Color(0xFFE65100), size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "📌 Đang gọi món cho ${matchingTable.name} (Ghép chung với ${matchingTable.parentTableName ?? 'bàn chính'}${orderCode != null && orderCode.isNotEmpty ? ' - Đơn hàng #$orderCode' : ''})",
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFE65100),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Trường hợp 2: Bàn chính có các bàn phụ ghép vào
    if (matchingTable.mergedTableNames != null &&
        matchingTable.mergedTableNames!.isNotEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: const Color(0xFFF3E8FF),
        child: Row(
          children: [
            Icon(Icons.link_rounded, color: Colors.purple.shade700, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Bàn chính ${matchingTable.name} (Đang ghép cùng bàn: ${matchingTable.mergedTableNames!.join(', ')})",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple.shade900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  //  THỰC ĐƠN ĐẶT MÓN THEO BÀN ---
  Widget _buildMenuOrderingScreen(BuildContext context) {
    return Stack(
      children: [
        Column(
          children: [
            _buildMergedTableInfoBanner(),
            // Bộ lọc danh mục bo viền
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Obx(() {
                final cats = controller.categories;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: cats.map((cat) {
                      return Obx(() {
                        final isSelected = _selectedCategory.value == cat;
                        return GestureDetector(
                          onTap: () => _selectedCategory.value = cat,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            margin: const EdgeInsets.only(right: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 22, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? primaryColor.withOpacity(0.08)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? primaryColor
                                    : Colors.grey.shade300,
                                width: isSelected ? 1.8 : 1.0,
                              ),
                            ),
                            child: Text(
                              cat,
                              style: TextStyle(
                                color:
                                    isSelected ? primaryColor : Colors.black87,
                                fontWeight: isSelected
                                    ? FontWeight.w900
                                    : FontWeight.w500,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        );
                      });
                    }).toList(),
                  ),
                );
              }),
            ),
            const Divider(height: 1, color: Color(0xFFECEFF1)),

            // Lưới danh sách món
            Expanded(
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: CircularProgressIndicator());
                }

                final category = _selectedCategory.value;
                final filteredItems = controller.allItems.where((item) {
                  if (category == "Tất cả") return true;
                  if (category == "Chưa phân loại") {
                    return item.category.trim().isEmpty;
                  }
                  return item.category == category;
                }).toList();

                if (filteredItems.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.restaurant_menu_rounded,
                            size: 60, color: Colors.grey[300]),
                        const SizedBox(height: 16),
                        Text("Không có món ăn nào trong danh mục",
                            style: TextStyle(color: Colors.grey[500])),
                      ],
                    ),
                  );
                }

                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.76,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: filteredItems.length,
                  itemBuilder: (context, index) {
                    final item = filteredItems[index];
                    final isAvailable = item.isAvailable.value;

                    return Obx(() {
                      final qty = controller.cartItems[item.id] ?? 0;

                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.01),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            )
                          ],
                        ),
                        child: Stack(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Container(
                                    width: double.infinity,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF2F4F7),
                                      borderRadius: BorderRadius.only(
                                        topLeft: Radius.circular(11),
                                        topRight: Radius.circular(11),
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(11),
                                        topRight: Radius.circular(11),
                                      ),
                                      child: ColorFiltered(
                                        colorFilter: ColorFilter.mode(
                                          isAvailable
                                              ? Colors.transparent
                                              : Colors.grey,
                                          BlendMode.saturation,
                                        ),
                                        child: DisplayImage(
                                          imageUrl: item.imageUrl,
                                          width: double.infinity,
                                          height: double.infinity,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(12.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: isAvailable
                                              ? primaryColor
                                              : Colors.grey,
                                          decoration: isAvailable
                                              ? TextDecoration.none
                                              : TextDecoration.lineThrough,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            _formatCurrency(item.price),
                                            style: TextStyle(
                                              color: isAvailable
                                                  ? Colors.black54
                                                  : Colors.grey,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              decoration: isAvailable
                                                  ? TextDecoration.none
                                                  : TextDecoration.lineThrough,
                                            ),
                                          ),
                                          if (isAvailable)
                                            GestureDetector(
                                              onTap: () =>
                                                  controller.addToCart(item),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(6),
                                                decoration: BoxDecoration(
                                                  color: primaryColor,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(Icons.add,
                                                    color: Colors.white,
                                                    size: 18),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (!isAvailable)
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.4),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 40.0),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.9),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          border: Border.all(
                                              color: Colors.grey.shade300),
                                        ),
                                        child: const Text(
                                          "HẾT MÓN",
                                          style: TextStyle(
                                            color: Colors.grey,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (qty > 0)
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: primaryColor,
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.1),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      )
                                    ],
                                  ),
                                  child: Text(
                                    "x$qty",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    });
                  },
                );
              }),
            ),
          ],
        ),

        // Hộp nổi hiển thị tóm tắt giỏ hàng
        Obx(() {
          final totalQty = controller.totalCartItemCount;
          if (totalQty == 0) return const SizedBox.shrink();

          return Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 15,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Đặt món",
                        style: TextStyle(
                            color: Colors.grey,
                            fontSize: 11,
                            fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        "$totalQty Món • ${_formatCurrency(controller.totalCartAmount)}",
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 42,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        elevation: 0,
                      ),
                      onPressed: () => _showCartBottomSheet(context),
                      child: const Text(
                        "Xem Đơn Hàng",
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final selectedTable = controller.selectedTable.value;

      return Scaffold(
        backgroundColor: lightBgColor,
        appBar: AppBar(
          title: Text(
            "Đặt món - Bàn số $selectedTable",
            style: const TextStyle(
                color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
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
              icon: const Icon(Icons.refresh_rounded, color: Colors.black),
              onPressed: () {
                controller.clearCart();
                Get.snackbar(
                    "Làm mới", "Đã đặt lại giỏ hàng của $selectedTable",
                    backgroundColor: Colors.grey[800], colorText: Colors.white);
              },
            )
          ],
        ),
        body: SafeArea(
          child: _buildMenuOrderingScreen(context),
        ),
      );
    });
  }

  void _showUpdateQuantityDialog(BuildContext context, dynamic item, int currentQty) {
    final textController = TextEditingController(text: currentQty.toString());
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text("Nhập số lượng"),
        content: TextField(
          controller: textController,
          keyboardType: TextInputType.number,
          autofocus: true,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
          ],
          decoration: const InputDecoration(
            hintText: "Nhập số lượng món ăn",
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primaryColor),
            onPressed: () {
              final val = int.tryParse(textController.text);
              if (val != null) {
                controller.updateCartQuantity(item, val);
                Get.back();
              } else {
                Get.snackbar(
                  "Lỗi",
                  "Vui lòng nhập số nguyên hợp lệ",
                  backgroundColor: Colors.redAccent,
                  colorText: Colors.white,
                );
              }
            },
            child: const Text("Xác nhận", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
