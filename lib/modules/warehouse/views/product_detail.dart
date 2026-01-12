import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/modules/warehouse/views/edit_product.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ProductDetailPage extends StatelessWidget {
  final Product product;

  const ProductDetailPage({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- 1. Custom Top Bar (Back & Edit) ---
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => Get.back(),
                    child: const Row(
                      children: [
                        Icon(Icons.arrow_back,
                            size: 22, color: Color.fromARGB(255, 0, 0, 0)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_note,
                        size: 30, color: Colors.black),
                    onPressed: () =>
                        Get.to(() => EditProductPage(product: product)),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // --- 2. Phần thông tin trên (Ảnh + Thông số) ---
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 160,
                    height: 220,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: DisplayImage(
                      imageUrl: product.imageUrl,
                      width: 160,
                      height: 220,
                    ),
                  ),
                  const SizedBox(width: 25),

                  // Thông tin bên phải
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 10),

                        // --- THÊM PHẦN PHÂN LOẠI Ở ĐÂY ---
                        Text(
                          // Thêm chữ "Phân loại: " vào trước biến product.category
                          "Phân loại: ${product.category}",
                          style: const TextStyle(
                            color: Color.fromARGB(
                                255, 0, 0, 0), // Màu tím xanh chủ đạo
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 5),

                        Text(
                          product.name,
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 15),

                        // Label Nhà cung cấp
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F0F5),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            product.provider,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          "Giá: ${product.price} vnđ",
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: Colors.lightBlue),
                        ),
                        const SizedBox(height: 15),

                        // Hiển thị SKU
                        Row(
                          children: [
                            // const Icon(Icons.qr_code_2_rounded,
                            //     color: Colors.grey, size: 20),
                            // const SizedBox(width: 8),
                            Text(
                              "SKU: ${product.sku.isNotEmpty ? product.sku : 'N/A'}",
                              style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // --- 3. Phần Mô tả ---
              const Center(
                child: Text("Mô tả",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              const Divider(thickness: 1, color: Colors.black12),
              const SizedBox(height: 15),

              Text(
                product.name,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Text(
                product.description.isEmpty
                    ? "Chưa có mô tả cho sản phẩm này."
                    : product.description,
                style: const TextStyle(
                    fontSize: 16, color: Colors.black87, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
