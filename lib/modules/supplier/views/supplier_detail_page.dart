import 'package:ezbiz/modules/supplier/services/supplier_service.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/supplier/models/supplier_model.dart';
import 'package:ezbiz/modules/supplier/views/edit_supplier_page.dart';
import 'package:ezbiz/modules/warehouse/views/product_detail.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

class SupplierDetailPage extends StatefulWidget {
  final Supplier supplier;
  const SupplierDetailPage({super.key, required this.supplier});

  @override
  State<SupplierDetailPage> createState() => _SupplierDetailPageState();
}

class _SupplierDetailPageState extends State<SupplierDetailPage> {
  late Supplier _currentSupplier;
  final Color primaryColor = const Color(0xFF2211C2);

  @override
  void initState() {
    super.initState();
    _currentSupplier = widget.supplier;
    _refreshSupplierDetails();
  }

  Future<void> _refreshSupplierDetails() async {
    final freshSupplier =
        await SupplierService.getSupplierById(_currentSupplier.id);
    if (freshSupplier != null && mounted) {
      setState(() {
        _currentSupplier = freshSupplier;
      });
    }
  }

  // Logic xử lý event
  void _onEditSupplier() async {
    final result =
        await Get.to(() => EditSupplierPage(supplier: _currentSupplier));
    if (result != null && result is Supplier) {
      setState(() {
        _currentSupplier = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Hồ sơ Nhà cung cấp",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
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
            onPressed: _onEditSupplier,
            icon: Icon(Icons.edit, color: Colors.black, size: 24),
            tooltip: "Chỉnh sửa",
          ),
          const SizedBox(width: 8), // Khoảng cách giữa mép màn hình
        ],
      ),
      body: Column(
        children: [
          // Thông tin cơ bản
          Container(
            color: Colors.white,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: _currentSupplier.id,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: DisplayImage(
                            imageUrl: _currentSupplier.imageUrl,
                            width: 80,
                            height: 80),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_currentSupplier.name,
                              style: const TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          // Hiển thị danh mục bằng chữ đậm màu tím
                          _currentSupplier.categories.isEmpty
                              ? const Text("Chưa phân loại",
                                  style: TextStyle(color: Colors.grey))
                              : Text(
                                  _currentSupplier.categories.join(" • "),
                                  style: TextStyle(
                                      color: primaryColor,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14),
                                ),
                        ],
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 25),

                // Thay thế Quick Action Icons == thông tin liên hệ trực tiếp
                _buildInfoRow("Số điện thoại", _currentSupplier.phone,
                    isActionable: true,
                    onTap: () => launchUrl(
                        Uri(scheme: 'tel', path: _currentSupplier.phone))),
                const SizedBox(height: 12),
                _buildInfoRow("Email liên hệ", _currentSupplier.email,
                    isActionable: true,
                    onTap: () => launchUrl(
                        Uri(scheme: 'mailto', path: _currentSupplier.email))),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Địa chỉ và tài chính 
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _buildInfoRow("Địa chỉ trụ sở", _currentSupplier.address),
                  const Divider(height: 30, color: Color(0xFFEEEEEE)),
                  _buildInfoRow(
                      "Công nợ hiện tại",
                      NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                          .format(_currentSupplier.debt),
                      valueColor: (_currentSupplier.debt) > 0
                          ? Colors.redAccent
                          : Colors.green,
                      isBold: true),
                ],
              ),
            ),
          ),

          // Danh sách sản phẩm
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 25, 20, 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("DANH MỤC SẢN PHẨM",
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Colors.grey)),
                StreamBuilder<List<Product>>(
                    stream: ProductController()
                        .getProductsBySupplier(_currentSupplier.name),
                    builder: (context, snapshot) {
                      int count = snapshot.data?.length ?? 0;
                      return Text("$count mặt hàng",
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 13));
                    }),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<List<Product>>(
              stream: ProductController()
                  .getProductsBySupplier(_currentSupplier.name),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(
                      child: Text("Không có sản phẩm nào",
                          style: TextStyle(color: Colors.grey)));
                }

                final products = snapshot.data!;
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final p = products[index];
                    return _buildProductItem(p);
                  },
                );
              },
            ),
          )
        ],
      ),
    );
  }

  // Các widget phụ

  // Hiển thị một hàng thông tin Nhãn: Giá trị
  Widget _buildInfoRow(String label, String value,
      {Color? valueColor,
      bool isBold = false,
      bool isActionable = false,
      VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label,
                style: const TextStyle(color: Colors.grey, fontSize: 13)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? "Chưa cập nhật" : value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
                color: isActionable
                    ? Colors.black
                    : (valueColor ?? Colors.black87),
                decoration: isActionable
                    ? TextDecoration.underline
                    : TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Hiển thị từng sản phẩm trong danh sách
  Widget _buildProductItem(Product p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () => Get.to(() => ProductDetailPage(product: p)),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: DisplayImage(imageUrl: p.imageUrl, width: 50, height: 50),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text("Tồn kho: ${p.stock}",
                      style: TextStyle(
                          color: p.stock < 10
                              ? Colors.redAccent
                              : Colors.grey[600],
                          fontSize: 12,
                          fontWeight: p.stock < 10
                              ? FontWeight.bold
                              : FontWeight.normal)),
                ],
              ),
            ),
            Text(
              NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                  .format(p.price),
              style:
                  TextStyle(fontWeight: FontWeight.bold, color: primaryColor),
            ),
          ],
        ),
      ),
    );
  }
}
