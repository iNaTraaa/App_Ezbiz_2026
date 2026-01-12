import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/models/supplier_model.dart';
import 'package:ezbiz/modules/supplier/views/edit_supplier_page.dart';
// Đảm bảo bạn đã import trang chi tiết sản phẩm
import 'package:ezbiz/modules/warehouse/views/product_detail.dart'; 
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SupplierDetailPage extends StatelessWidget {
  final Supplier supplier;
  const SupplierDetailPage({super.key, required this.supplier});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(supplier.name),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note, size: 28),
            onPressed: () {
              Get.to(() => EditSupplierPage(supplier: supplier));
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Thông tin nhà cung cấp
          Container(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: DisplayImage(
                      imageUrl: supplier.imageUrl, width: 100, height: 100),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(supplier.name,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text("SĐT: ${supplier.phone}",
                          style: const TextStyle(color: Colors.grey)),
                      Text("Địa chỉ: ${supplier.address}",
                          style: const TextStyle(color: Colors.grey),
                          maxLines: 2),
                      Text(
                        "Email: ${supplier.email}",
                        style: const TextStyle(color: Colors.grey),
                        maxLines: 2,
                      )
                    ],
                  ),
                )
              ],
            ),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text("Sản phẩm cung cấp",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),

          // 2. Danh sách sản phẩm
          Expanded(
            child: StreamBuilder<List<Product>>(
              stream: DatabaseService().getProductsBySupplier(supplier.name),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(
                      child: Text("Nhà cung cấp này chưa có sản phẩm trong kho"));
                }

                final products = snapshot.data!;
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final p = products[index];
                    
                    return ListTile(
                      // --- THÊM SỰ KIỆN NHẤN TẠI ĐÂY ---
                      onTap: () {
                        Get.to(() => ProductDetailPage(product: p));
                      },
                      contentPadding: const EdgeInsets.symmetric(vertical: 5),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: DisplayImage(
                            imageUrl: p.imageUrl, width: 50, height: 50),
                      ),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text("Tồn kho: ${p.stock}"),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text("${p.price}đ",
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, color: Colors.blue)),
                          const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          )
        ],
      ),
    );
  }
}