import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/fnb/menu/models/food_item_model.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/menu/views/add_food_item_page.dart';
import 'package:ezbiz/modules/fnb/menu/views/food_item_detail_page.dart';

// Giao diện quản lý thực đơn hiện đại kết nối trực tiếp API Backend
class FoodItemsPage extends StatelessWidget {
  final bool isEmbedded;
  const FoodItemsPage({super.key, this.isEmbedded = false});

  @override
  Widget build(BuildContext context) {
    final FoodItemController controller = Get.put(FoodItemController());
    final primaryColor = const Color(0xFF2211C2); // Đồng bộ với màu tím của bên Tạp hóa
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      appBar: isEmbedded
          ? null
          : AppBar(
              title: const Text(
                "Thực đơn & Món ăn",
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              elevation: 0,
              centerTitle: true,
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: () {
                    controller.loadData(loadCats: true);
                  },
                )
              ],
            ),
      body: Obx(() {
        return Stack(
          children: [
            Column(
              children: [
                // 1. Thanh tìm kiếm hiện đại tích hợp Voice Search Mock
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 15,
                          offset: const Offset(0, 4),
                        )
                      ],
                    ),
                    child: TextField(
                      onChanged: (val) => controller.searchQuery.value = val,
                      decoration: InputDecoration(
                        hintText: "Tìm món ăn, đồ uống...",
                        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                        prefixIcon: Icon(Icons.search, color: primaryColor),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ),

                // 2. Bộ lọc danh mục trượt ngang tối giản dạng Flat Chips
                SizedBox(
                  height: 44,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
                    itemCount: controller.categories.length,
                    itemBuilder: (context, index) {
                      final category = controller.categories[index];
                      return Obx(() {
                        final isSelected = controller.selectedCategory.value == category;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: GestureDetector(
                            onTap: () => controller.selectedCategory.value = category,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? primaryColor.withOpacity(0.1)
                                    : const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Text(
                                  category,
                                  style: TextStyle(
                                    color: isSelected ? primaryColor : Colors.grey.shade700,
                                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      });
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // 3. Grid chứa thẻ món ăn trực quan hỗ trợ lọc realtime từ API
                Expanded(
                  child: Obx(() {
                    if (controller.isLoading.value) {
                      return _buildShimmerGrid();
                    }
                    final items = controller.allItems;
                    if (items.isEmpty) {
                      return _buildEmptyState();
                    }

                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 0.78,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return _buildFoodItemCard(context, item, primaryColor, currencyFormat, controller);
                      },
                    );
                  }),
                ),
              ],
            ),
          ],
        );
      }),

      // 4. FAB Thêm món ăn mới phong cách mở rộng
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Get.to(() => const AddFoodItemPage()),
        backgroundColor: primaryColor,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Thêm món", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  // Thẻ món ăn trực quan (Food Card)
  Widget _buildFoodItemCard(
    BuildContext context, 
    FoodItem item, 
    Color primaryColor, 
    NumberFormat currencyFormat,
    FoodItemController controller,
  ) {
    return Obx(() {
      final isAvailable = item.isAvailable.value;
      return GestureDetector(
        onTap: () => Get.to(() => FoodItemDetailPage(item: item)),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: isAvailable ? 1.0 : 0.65,
          child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isAvailable ? 0.03 : 0.01),
                blurRadius: 15,
                offset: const Offset(0, 6),
              )
            ],
            border: Border.all(
              color: isAvailable ? Colors.transparent : Colors.grey.shade300,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Ảnh món ăn có Badge Tạm hết mờ nền dạng Glassmorphism
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                        child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                            ? Image.network(
                                item.imageUrl!.startsWith('http')
                                    ? item.imageUrl!
                                    : "${AppConfig.baseUrl}${item.imageUrl!}",
                                fit: BoxFit.cover,
                                errorBuilder: (context, _, __) => Container(
                                  color: Colors.grey.shade100,
                                  child: Icon(Icons.restaurant, color: Colors.grey.shade400, size: 40),
                                ),
                              )
                            : Container(
                                color: Colors.grey.shade100,
                                child: Icon(Icons.restaurant, color: Colors.grey.shade400, size: 40),
                              ),
                      ),
                    ),
                    if (!isAvailable)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.35),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                          ),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.all(Radius.circular(12)),
                              ),
                              child: const Text(
                                "TẠM HẾT",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Danh mục nhỏ
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.category,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ),
                    // Nút xoá món ăn ở góc trên phải
                    // Positioned(
                    //   top: 6,
                    //   right: 6,
                    //   child: GestureDetector(
                    //     onTap: () => _confirmDeleteFoodItem(context, item, controller),
                    //     child: Container(
                    //       padding: const EdgeInsets.all(6),
                    //       decoration: BoxDecoration(
                    //         color: Colors.white.withOpacity(0.9),
                    //         shape: BoxShape.circle,
                    //       ),
                    //       child: const Icon(
                    //         Icons.delete_outline,
                    //         color: Colors.redAccent,
                    //         size: 16,
                    //       ),
                    //     ),
                    //   ),
                    // ),
                  ],
                ),
              ),

              // Thông tin tên, giá bán và Switch trạng thái
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: isAvailable ? Colors.black87 : Colors.black54,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    // Hiển thị mô tả ngắn nếu có
                    if (item.description.isNotEmpty)
                      Text(
                        item.description,
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 4),
                    Text(
                      currencyFormat.format(item.price),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: isAvailable ? Colors.orange.shade800 : Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Dòng trạng thái thay đổi nhanh Còn/Hết món
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isAvailable ? "Còn món" : "Hết món",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isAvailable ? Colors.green : Colors.red,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            controller.toggleAvailability(item);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 44,
                            height: 24,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: isAvailable ? Colors.green : Colors.grey.shade300,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            alignment: isAvailable ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              width: 18,
                              height: 18,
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
                    )
                  ],
                ),
              )
            ],
          ),
        ),
      ),
    );
  });
}

  // Khung rỗng khi không có kết quả tìm kiếm
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          const Text(
            "Không tìm thấy món ăn nào",
            style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          const Text(
            "Hãy thử tìm kiếm hoặc tạo món mới",
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // Hộp thoại xác nhận xoá món ăn
  void _confirmDeleteFoodItem(BuildContext context, FoodItem item, FoodItemController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Xác nhận xoá"),
        content: Text("Bạn có chắc chắn muốn xoá món '${item.name}' khỏi thực đơn?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.pop(context);
              controller.removeFoodItem(item);
            },
            child: const Text("Xoá", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  // Lưới thẻ Shimmer Skeleton hiển thị khi đang tải dữ liệu từ API
  Widget _buildShimmerGrid() {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.78,
      ),
      itemCount: 6, // Giả lập 6 thẻ shimmer
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 15,
                offset: const Offset(0, 6),
              )
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thẻ ảnh món ăn dạng Shimmer
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.all(8.0),
                  child: ShimmerPlaceholder(
                    width: double.infinity,
                    height: double.infinity,
                    borderRadius: 20,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tên món ăn dạng Shimmer
                    const ShimmerPlaceholder(width: 120, height: 14, borderRadius: 4),
                    const SizedBox(height: 6),
                    // Mô tả món ăn dạng Shimmer
                    const ShimmerPlaceholder(width: 80, height: 10, borderRadius: 3),
                    const SizedBox(height: 8),
                    // Giá bán dạng Shimmer
                    const ShimmerPlaceholder(width: 60, height: 14, borderRadius: 4),
                    const SizedBox(height: 10),
                    // Trạng thái và nút gạt dạng Shimmer
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        ShimmerPlaceholder(width: 50, height: 12, borderRadius: 3),
                        ShimmerPlaceholder(width: 35, height: 18, borderRadius: 9),
                      ],
                    )
                  ],
                ),
              )
            ],
          ),
        );
      },
    );
  }
}

// Widget hiệu ứng Shimmer hoạt họa dùng chung độc lập
class ShimmerPlaceholder extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerPlaceholder({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<ShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
          ),
        );
      },
    );
  }
}
