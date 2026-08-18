import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';

class DineInCheckoutPage extends StatefulWidget {
  const DineInCheckoutPage({super.key});

  @override
  State<DineInCheckoutPage> createState() => _DineInCheckoutPageState();
}

class _DineInCheckoutPageState extends State<DineInCheckoutPage> {
  final FoodItemController controller = Get.put(FoodItemController());
  
  final Color primaryColor = const Color(0xFF2211C2);
  final Color lightBgColor = const Color(0xFFF8F9FD);
  
  // Trạng thái điều hướng cục bộ: "table_selection" hoặc "menu_ordering"
  final RxString _viewState = "table_selection".obs;
  final RxString _selectedCategory = "Tất cả".obs;

  final List<String> _mockTables = List.generate(12, (index) => "Bàn ${index + 1}");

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
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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
                        icon: const Icon(Icons.delete_sweep, color: Colors.redAccent, size: 20),
                        label: const Text("Xóa sạch", style: TextStyle(color: Colors.redAccent)),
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
                              Icon(Icons.shopping_basket_outlined, size: 70, color: Colors.grey[300]),
                              const SizedBox(height: 16),
                              Text("Giỏ hàng của bạn đang trống", style: TextStyle(color: Colors.grey[500])),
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
                                border: Border.all(color: Colors.black.withOpacity(0.02)),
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
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _formatCurrency(item.price),
                                          style: TextStyle(color: Colors.orange[800], fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                                        onPressed: () => controller.removeFromCart(item),
                                      ),
                                      Text(
                                        "$qty",
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                      ),
                                      IconButton(
                                        icon: Icon(Icons.add_circle_outline, color: primaryColor),
                                        onPressed: () => controller.addToCart(item),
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
                          const Text("Tổng số tiền", style: TextStyle(fontSize: 15, color: Colors.grey)),
                          Text(
                            _formatCurrency(controller.totalCartAmount),
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: primaryColor),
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
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          ),
                          onPressed: cartList.isEmpty
                              ? null
                              : () {
                                  Navigator.pop(context);
                                  _confirmAndCheckout();
                                },
                          child: const Text(
                            "XÁC NHẬN ĐƠN HÀNG",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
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

  // Hộp thoại xác nhận gọi món
  void _confirmAndCheckout() {
    final table = controller.selectedTable.value;
    final total = controller.totalCartAmount;
    final cartList = controller.selectedFoodItems;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Xác nhận thông tin", style: TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Hình thức: Ăn tại chỗ", style: const TextStyle(fontWeight: FontWeight.w500)),
              Text("Vị trí: $table", style: const TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              const Text("Chi tiết các món ăn:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...cartList.map((entry) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text("${entry.key.name} x${entry.value}")),
                        Text(_formatCurrency(entry.key.price * entry.value)),
                      ],
                    ),
                  )),
              const SizedBox(height: 8),
              const Divider(),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Tổng thanh toán:", style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    _formatCurrency(total),
                    style: TextStyle(fontWeight: FontWeight.bold, color: primaryColor, fontSize: 16),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.pop(context);
              controller.clearCart();
              
              Get.snackbar(
                "Thành công",
                "Đơn gọi món tại $table đã được ghi nhận thành công!",
                backgroundColor: Colors.green,
                colorText: Colors.white,
                margin: const EdgeInsets.all(15),
              );

              _viewState.value = "table_selection";
            },
            child: const Text("Xác nhận", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- GIAO DIỆN 1: CHỌN SƠ ĐỒ BÀN ---
  Widget _buildTableSelectionScreen() {
    return Column(
      children: [
        Container(
          color: Colors.white,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Sơ đồ bàn phục vụ",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                "Vui lòng chọn một bàn để ghi nhận danh sách gọi món",
                style: TextStyle(fontSize: 13, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFECEFF1)),

        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(20),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 1.0,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: _mockTables.length,
            itemBuilder: (context, index) {
              final tableName = _mockTables[index];
              
              return Obx(() {
                final itemsCount = controller.getCartItemCountForTable(tableName);
                final hasOrder = itemsCount > 0;
                final totalAmount = controller.getCartTotalAmountForTable(tableName);

                return GestureDetector(
                  onTap: () {
                    controller.selectedTable.value = tableName;
                    _viewState.value = "menu_ordering";
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    decoration: BoxDecoration(
                      color: hasOrder ? primaryColor.withOpacity(0.08) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: hasOrder ? primaryColor : Colors.grey.shade200,
                        width: hasOrder ? 2.0 : 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        )
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.table_restaurant_rounded,
                          color: hasOrder ? primaryColor : Colors.grey[600],
                          size: 32,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tableName,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: hasOrder ? primaryColor : Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hasOrder ? "$itemsCount món • ${_formatCurrency(totalAmount)}" : "Bàn trống",
                          style: TextStyle(
                            fontSize: 10,
                            color: hasOrder ? primaryColor.withOpacity(0.8) : Colors.green[700],
                            fontWeight: hasOrder ? FontWeight.bold : FontWeight.normal,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              });
            },
          ),
        ),
      ],
    );
  }

  // --- GIAO DIỆN 2: THỰC ĐƠN ĐẶT MÓN THEO BÀN ---
  Widget _buildMenuOrderingScreen(BuildContext context) {
    return Stack(
      children: [
        Column(
          children: [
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
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? primaryColor.withOpacity(0.08) : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected ? primaryColor : Colors.grey.shade300,
                                width: isSelected ? 1.8 : 1.0,
                              ),
                            ),
                            child: Text(
                              cat,
                              style: TextStyle(
                                color: isSelected ? primaryColor : Colors.black87,
                                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w500,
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
                        Icon(Icons.restaurant_menu_rounded, size: 60, color: Colors.grey[300]),
                        const SizedBox(height: 16),
                        Text("Không có món ăn nào trong danh mục", style: TextStyle(color: Colors.grey[500])),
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
                                          isAvailable ? Colors.transparent : Colors.grey,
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
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: isAvailable ? Colors.black87 : Colors.grey,
                                          decoration: isAvailable ? TextDecoration.none : TextDecoration.lineThrough,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            _formatCurrency(item.price),
                                            style: TextStyle(
                                              color: isAvailable ? Colors.black54 : Colors.grey,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              decoration: isAvailable ? TextDecoration.none : TextDecoration.lineThrough,
                                            ),
                                          ),
                                          if (isAvailable)
                                            GestureDetector(
                                              onTap: () => controller.addToCart(item),
                                              child: Container(
                                                padding: const EdgeInsets.all(6),
                                                decoration: BoxDecoration(
                                                  color: primaryColor,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(Icons.add, color: Colors.white, size: 18),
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
                                      padding: const EdgeInsets.only(bottom: 40.0),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.9),
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: Colors.grey.shade300),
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
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                        "Current Order",
                        style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.w500),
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        elevation: 0,
                      ),
                      onPressed: () => _showCartBottomSheet(context),
                      child: const Text(
                        "View Order",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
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
      final viewState = _viewState.value;
      final selectedTable = controller.selectedTable.value;

      String title = viewState == "table_selection" ? "Chọn bàn phục vụ" : "Đặt món - $selectedTable";

      return Scaffold(
        backgroundColor: lightBgColor,
        appBar: AppBar(
          title: Text(
            title,
            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
          ),
          backgroundColor: Colors.white,
          elevation: 0.5,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black, size: 20),
            onPressed: () {
              if (viewState == "menu_ordering") {
                _viewState.value = "table_selection";
              } else {
                Get.back();
              }
            },
          ),
          actions: [
            if (viewState == "menu_ordering")
              IconButton(
                icon: const Icon(Icons.refresh_rounded, color: Colors.black),
                onPressed: () {
                  controller.clearCart();
                  Get.snackbar("Làm mới", "Đã đặt lại giỏ hàng của $selectedTable",
                      backgroundColor: Colors.grey[800], colorText: Colors.white);
                },
              )
          ],
        ),
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: viewState == "table_selection"
                ? _buildTableSelectionScreen()
                : _buildMenuOrderingScreen(context),
          ),
        ),
      );
    });
  }
}
