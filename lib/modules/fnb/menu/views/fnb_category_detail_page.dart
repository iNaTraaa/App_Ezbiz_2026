import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/fnb/menu/services/food_item_service.dart';
import 'package:ezbiz/modules/fnb/menu/models/food_item_model.dart';
import 'package:ezbiz/modules/fnb/menu/views/food_item_detail_page.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:ezbiz/core/utils/currency_format.dart';
import 'package:ezbiz/modules/fnb/menu/views/food_items_page.dart';

class FnbCategoryDetailPage extends StatelessWidget {
  final String categoryName;
  const FnbCategoryDetailPage({super.key, required this.categoryName});

  @override
  Widget build(BuildContext context) {
    final FoodItemService service = FoodItemService();
    final Color primaryColor = const Color(0xFF2211C2);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          categoryName,
          style:
              const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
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
      body: FutureBuilder<List<FoodItem>>(
        future: service.fetchFoodItems(category: categoryName),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildShimmerList();
          }
          if (snapshot.hasError) {
            return const Center(child: Text("Đã xảy ra lỗi khi tải món ăn"));
          }
          final items = snapshot.data ?? [];

          // Lọc thủ công nếu categoryName là "Chưa phân loại"
          final filtered = categoryName == "Chưa phân loại"
              ? items.where((item) => item.category.trim().isEmpty).toList()
              : items;

          if (filtered.isEmpty) {
            return const Center(
              child: Text(
                "Không có món ăn nào trong danh mục này",
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final item = filtered[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                elevation: 1,
                shadowColor: Colors.black.withOpacity(0.05),
                child: ListTile(
                  onTap: () => Get.to(() => FoodItemDetailPage(item: item)),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: DisplayImage(
                      imageUrl: item.imageUrl,
                      width: 50,
                      height: 50,
                    ),
                  ),
                  title: Text(
                    item.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  subtitle: Obx(() => Text(
                        item.isAvailable.value ? "Đang mở bán" : "Tạm hết món",
                        style: TextStyle(
                          color: item.isAvailable.value
                              ? Colors.green
                              : Colors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      )),
                  trailing: Text(
                    CurrencyFormat.format(item.price),
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          elevation: 1,
          shadowColor: Colors.black.withOpacity(0.05),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                const ShimmerPlaceholder(
                  width: 50,
                  height: 50,
                  borderRadius: 8,
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ShimmerPlaceholder(
                      width: 140,
                      height: 16,
                      borderRadius: 4,
                    ),
                    const SizedBox(height: 8),
                    const ShimmerPlaceholder(
                      width: 80,
                      height: 12,
                      borderRadius: 3,
                    ),
                  ],
                ),
                const Spacer(),
                const ShimmerPlaceholder(
                  width: 70,
                  height: 16,
                  borderRadius: 4,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
