import 'package:ezbiz/modules/category/models/category_model.dart';
import 'package:ezbiz/modules/checkout/controllers/order_controller.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/category/controllers/category_controller.dart';
import 'package:ezbiz/core/utils/currency_format.dart';
import 'package:ezbiz/modules/warehouse/views/all_product.dart';
import 'package:ezbiz/modules/warehouse/views/best_selling_page.dart';
import 'package:ezbiz/modules/warehouse/views/product_detail.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ProductBody extends StatefulWidget {
  const ProductBody({super.key});

  @override
  State<ProductBody> createState() => _ProductBodyState();
}

class _ProductBodyState extends State<ProductBody> {
  String _selectedCategory = "Phân loại";

  final ProductController productController = Get.put(ProductController());

  OrderController get orderController {
    if (Get.isRegistered<OrderController>()) {
      return Get.find<OrderController>();
    } else {
      return Get.put(OrderController());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),
          _buildCategoryTags(),

          // Phần bán chạy nhất
          _buildSectionHeader(
            title: "Bán chạy nhất",
            onTap: () {
              List<OrderModel> currentOrders = orderController.orders;
              Get.to(() => BestSellingPage(
                    orders: currentOrders,
                    allProducts: productController.productList,
                  ));
            },
          ),
          // Danh sách bán chạy
          _buildBestSellingList(),

          // Tất cả sản phẩm
          _buildSectionHeader(
            title: "Tất cả sản phẩm",
            onTap: () {
              Get.to(() => const AllProductsPage());
            },
          ),
          // Danh sách thường (Lọc theo danh mục)
          _buildProductHorizontalList(
              productController.getFilteredProducts(_selectedCategory)),

          const SizedBox(height: 100),
        ],
      ),
    );
  }

// Giao diện
  Widget _buildBestSellingList() {
    return SizedBox(
      height: 280,
      // Sử dụng Obx để lắng nghe thay đổi từ đơn hàng và sản phẩm
      child: Obx(() {
        // Lấy dữ liệu trực tiếp từ RxList
        final orders = orderController.orders;
        final products = productController.productList;

        if (products.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // Tính toán số lượng bán
        Map<String, int> salesData = {};
        for (var order in orders) {
          if (order.status == 'completed') {
            for (var item in order.items) {
              String name = item.productName ?? "";
              if (name.isNotEmpty) {
                salesData[name] = (salesData[name] ?? 0) + item.quantity;
              }
            }
          }
        }

        // Lọc & sắp xếp
        List<Product> rankedProducts = products.where((p) {
          return (salesData[p.name] ?? 0) > 0; // Chỉ lấy sp có lượt bán > 0
        }).toList();

        rankedProducts.sort((a, b) {
          int soldA = salesData[a.name] ?? 0;
          int soldB = salesData[b.name] ?? 0;
          return soldB.compareTo(soldA); // Giảm dần
        });

        // Giới hạn top 10 sản phẩm
        if (rankedProducts.length > 10) {
          rankedProducts = rankedProducts.take(10).toList();
        }
        // Nếu không có sản phẩm nào được bán
        if (rankedProducts.isEmpty) {
          return const Center(
              child: Text("Chưa có sản phẩm nào bán chạy",
                  style: TextStyle(color: Colors.grey)));
        }

        //Hiển thị list theo chiều ngang
        return ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(left: 16),
          itemCount: rankedProducts.length,
          itemBuilder: (context, index) {
            final product = rankedProducts[index];
            final int soldQty = salesData[product.name] ?? 0;
            return _buildBestSellingCard(product, index + 1, soldQty);
          },
        );
      }),
    );
  }

  // Thẻ sản phẩm bán chạy
  Widget _buildBestSellingCard(Product product, int rank, int soldQty) {
    Color badgeColor;
    if (rank == 1)
      badgeColor = const Color(0xFFFFD700); // Vàng
    else if (rank == 2)
      badgeColor = const Color(0xFFC0C0C0); // Bạc
    else if (rank == 3)
      badgeColor = const Color(0xFFCD7F32); // Đồng
    else
      badgeColor = const Color(0xFF2211C2); // Các hạng khác

    return GestureDetector(
      onTap: () => Get.to(() => ProductDetailPage(product: product)),
      child: Container(
        width: 150,
        margin: const EdgeInsets.only(right: 15, bottom: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 5,
              offset: const Offset(0, 3),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ảnh + Badge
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
                          horizontal: 8, vertical: 4),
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
                              padding: EdgeInsets.only(right: 2),
                              child: Icon(Icons.emoji_events,
                                  color: Colors.white, size: 12),
                            ),
                          Text(
                            "TOP $rank",
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Thông tin
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(8.0), // Padding vừa phải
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
                              fontWeight: FontWeight.bold, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.local_fire_department,
                                size: 12, color: Colors.orange),
                            const SizedBox(width: 2),
                            // Dùng Flexible để tránh lỗi overflow khi số lượng lớn
                            Flexible(
                              child: Text(
                                "Đã bán: $soldQty",
                                style: TextStyle(
                                    color: Colors.orange[800],
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ],
                        )
                      ],
                    ),
                    // Dùng FittedBox cho giá tiền để tự co nhỏ nếu quá dài
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        CurrencyFormat.format(product.price),
                        style: const TextStyle(
                            color: Color(0xFF2211C2),
                            fontWeight: FontWeight.bold,
                            fontSize: 14),
                      ),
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

  // Giao diện danh sách sản phẩm bán chạy
  Widget _buildProductHorizontalList(Stream<List<Product>> productStream) {
    return SizedBox(
      height: 280,
      child: StreamBuilder<List<Product>>(
        stream: productStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text("Không có sản phẩm trong danh mục này",
                  style: TextStyle(color: Colors.grey)),
            );
          }

          final products = snapshot.data!;

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: 16),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final item = products[index];
              return _buildNormalProductCard(item, context);
            },
          );
        },
      ),
    );
  }

  // Giao diện sản phẩm
  Widget _buildNormalProductCard(Product product, BuildContext context) {
    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Get.to(() => ProductDetailPage(product: product)),
            child: Container(
              height: 180,
              width: 150,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(25),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: DisplayImage(
                  imageUrl: product.imageUrl,
                  width: 150,
                  height: 180,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            product.name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            product.provider,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          // Dùng FittedBox cho giá tiền ở đây luôn cho đồng bộ
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              CurrencyFormat.format(product.price),
              style: const TextStyle(
                  fontWeight: FontWeight.w600, color: Colors.lightBlue),
            ),
          ),
        ],
      ),
    );
  }

  // Giao diện header...
  Widget _buildSectionHeader(
      {required String title, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF333333)),
          ),
          GestureDetector(
            onTap: onTap,
            child: const Row(
              children: [
                Text("Xem thêm",
                    style: TextStyle(color: Colors.grey, fontSize: 16)),
                SizedBox(width: 4),
                Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Giao diện danh mục sản phẩm
  Widget _buildCategoryTags() {
    return SizedBox(
      height: 45,
      child: StreamBuilder<List<Category>>(
        stream: CategoryController().categories,
        builder: (context, catSnapshot) {
          return StreamBuilder<Map<String, int>>(
            stream: CategoryController().categoryCounts,
            builder: (context, countSnapshot) {
              List<String> displayCategories = ["Phân loại"];
              if (catSnapshot.hasData) {
                displayCategories
                    .addAll(catSnapshot.data!.map((c) => c.name).toList());
              }

              final counts = countSnapshot.data ?? {};
              int totalProducts =
                  counts.values.fold(0, (sum, count) => sum + count);

              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 16),
                itemCount: displayCategories.length,
                itemBuilder: (context, index) {
                  String catName = displayCategories[index];
                  bool isSelected = _selectedCategory == catName;
                  int count =
                      index == 0 ? totalProducts : (counts[catName] ?? 0);

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedCategory = catName;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 25),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: 14,
                                color: isSelected ? Colors.black : Colors.grey,
                              ),
                              children: [
                                TextSpan(
                                  text: catName,
                                  style: TextStyle(
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal),
                                ),
                                TextSpan(
                                  text: " ($count)",
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isSelected
                                        ? const Color.fromARGB(255, 8, 88, 207)
                                        : Colors.grey.shade400,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
