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

  // Danh sách sản phẩm đã được sắp xếp theo doanh số
  late List<Product> rankedProducts;
  // Map lưu trữ số lượng bán của từng sản phẩm
  late Map<String, int> salesData;

  @override
  void initState() {
    super.initState();
    _calculateAndSort();
  }

  void _calculateAndSort() {
    salesData = {};

    // Tính tổng số lượng bán từ các đơn hàng hoàn thành
    for (var order in widget.orders) {
      if (order.status == 'completed') {
        for (var item in order.items) {
          String name = item.productName ?? "";
          if (name.isNotEmpty) {
            salesData[name] = (salesData[name] ?? 0) + item.quantity;
          }
        }
      }
    }

    //  Lọc danh sách lấy những sản phẩm có lượt bán > 0
    rankedProducts = widget.allProducts.where((p) {
      int sold = salesData[p.name] ?? 0;
      return sold > 0; // đk phải có ít nhất 1 lượt bán
    }).toList();

    // Sắp xếp giảm dần theo số lượng bán
    rankedProducts.sort((a, b) {
      int soldA = salesData[a.name] ?? 0;
      int soldB = salesData[b.name] ?? 0;
      return soldB.compareTo(soldA); // Số lớn lên đầu
    });

    // Giới hạn chỉ lấy top 10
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
                childAspectRatio: 0.70,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: rankedProducts.length,
              itemBuilder: (context, index) {
                final product = rankedProducts[index];
                // Lấy số lượng đã bán từ Map
                final int soldQty = salesData[product.name] ?? 0;

                // Index + 1 là thứ hạng
                return _buildProductCard(product, index + 1, soldQty);
              },
            ),
    );
  }

  Widget _buildProductCard(Product product, int rank, int soldQty) {
    // Màu sắc cho Top 1, 2, 3
    Color badgeColor;
    if (rank == 1)
      badgeColor = const Color(0xFFFFD700); // Vàng
    else if (rank == 2)
      badgeColor = const Color(0xFFC0C0C0); // Bạc
    else if (rank == 3)
      badgeColor = const Color(0xFFCD7F32); // Đồng
    else
      badgeColor = const Color(0xFF2211C2); // Các hạng còn lại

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
            // Phần Ảnh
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

                  // Badge hiển thị thứ hạng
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

            // Phần thông tin chữ
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),

                        // Hiển thị số lượng đã bán
                        Row(
                          children: [
                            const Icon(Icons.local_fire_department,
                                size: 14, color: Colors.orange),
                            const SizedBox(width: 2),
                            Text(
                              "Đã bán: $soldQty",
                              style: TextStyle(
                                  color: Colors.orange[800],
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        )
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
