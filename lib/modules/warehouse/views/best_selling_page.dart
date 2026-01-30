import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/views/product_detail.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class BestSellingPage extends StatefulWidget {
  // Truyền vào danh sách đơn hàng để tính toán và danh sách sản phẩm để hiển thị
  final List<OrderModel> orders;
  final List<Product> allProducts;

  const BestSellingPage({
    super.key,
    required this.orders,
    required this.allProducts,
  });

  @override
  State<BestSellingPage> createState() => _BestSellingPageState();
}

class _BestSellingPageState extends State<BestSellingPage> {
  final Color primaryColor = const Color(0xFF2211C2);

  late List<Product> rankedProducts;
  late Map<String, int> salesData;
  late Map<String, Product> idToProduct;

  @override
  void initState() {
    super.initState();
    _calculateAndSort();
  }

  void _calculateAndSort() {
    salesData = {};
    idToProduct = {for (var p in widget.allProducts) p.id: p};
    // Gom nhóm theo productId
    for (var order in widget.orders) {
      if (order.status == 'completed') {
        for (var item in order.items) {
          final pid = item.productId;
          if (pid.isNotEmpty) {
            salesData[pid] = (salesData[pid] ?? 0) + item.quantity;
          }
        }
      }
    }
    // Lọc sản phẩm có bán > 0
    rankedProducts = salesData.keys
        .where((id) => idToProduct.containsKey(id))
        .map((id) => idToProduct[id]!)
        .toList();
    // Sắp xếp
    rankedProducts.sort((a, b) {
      int soldA = salesData[a.id] ?? 0;
      int soldB = salesData[b.id] ?? 0;
      return soldB.compareTo(soldA);
    });
    // Top 10
    if (rankedProducts.length > 10) {
      rankedProducts = rankedProducts.take(10).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          "Top Sản Phẩm Bán Chạy Nhất",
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
      body: rankedProducts.isEmpty
          ? _buildEmptyState()
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.65,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: rankedProducts.length,
              itemBuilder: (context, index) {
                final product = rankedProducts[index];
                final int soldQty = salesData[product.id] ?? 0;
                return _buildProductCard(product, index + 1, soldQty);
              },
            ),
    );
  }

  Widget _buildProductCard(Product product, int rank, int soldQty) {
    Color badgeColor;
    if (rank == 1)
      badgeColor = const Color(0xFFFFD700);
    else if (rank == 2)
      badgeColor = const Color(0xFFC0C0C0);
    else if (rank == 3)
      badgeColor = const Color(0xFFCD7F32);
    else
      badgeColor = const Color(0xFF2211C2);

    return GestureDetector(
      onTap: () => Get.to(() => ProductDetailPage(product: product)),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Phần Ảnh (Giữ nguyên Flex 3)
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                      child: DisplayImage(
                        imageUrl: product.imageUrl,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          bottomRight: Radius.circular(20),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (rank <= 3)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(Icons.emoji_events,
                                  color: Colors.white, size: 14),
                            ),
                          Text(
                            "TOP $rank",
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Phần thông tin chữ (Giữ Flex 2 nhưng tối ưu layout)
            Expanded(
              flex: 2,
              child: Padding(
                // [FIX] Giảm padding để nội dung có thêm không gian
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tên sản phẩm
                        Text(
                          product.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4), // Giảm khoảng cách

                        // Hàng hiển thị số lượng bán
                        Row(
                          children: [
                            const Icon(Icons.local_fire_department,
                                size: 14, color: Colors.orange),
                            const SizedBox(width: 2),
                            // [FIX] Dùng Flexible để tránh lỗi overflow ngang
                            Flexible(
                              child: Text(
                                "Đã bán: $soldQty",
                                style: TextStyle(
                                    color: Colors.orange[800],
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    // Giá tiền
                    Text(
                      NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                          .format(product.price),
                      style: TextStyle(
                          color: primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.trending_up, size: 80, color: Colors.grey),
          SizedBox(height: 16),
          Text("Chưa có sản phẩm nào được bán",
              style: TextStyle(color: Colors.grey, fontSize: 16)),
        ],
      ),
    );
  }
}
