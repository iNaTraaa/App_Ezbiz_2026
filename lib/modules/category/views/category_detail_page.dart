import 'package:ezbiz/models/category_model.dart';
import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/modules/category/views/edit_category_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:ezbiz/modules/warehouse/views/product_detail.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class CategoryDetailPage extends StatelessWidget {
  final Category category;
  const CategoryDetailPage({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(category.name),
        backgroundColor: Colors.white, foregroundColor: Colors.black, elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note),
            onPressed: () => Get.to(() => EditCategoryPage(category: category)),
          )
        ],
      ),
      body: StreamBuilder<List<Product>>(
        stream: DatabaseService().getProductsByCategory(category.name),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text("Không có sản phẩm nào"));
          
          final products = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final p = products[index];
              return ListTile(
                onTap: () => Get.to(() => ProductDetailPage(product: p)),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: DisplayImage(imageUrl: p.imageUrl, width: 50, height: 50),
                ),
                title: Text(p.name),
                subtitle: Text("SKU: ${p.sku}"),
                trailing: Text("${p.price}đ", style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
              );
            },
          );
        },
      ),
    );
  }
}