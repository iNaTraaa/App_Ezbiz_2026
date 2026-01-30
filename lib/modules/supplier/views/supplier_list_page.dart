import 'package:ezbiz/modules/supplier/models/supplier_model.dart';
import 'package:ezbiz/modules/supplier/views/add_supplier_page.dart';
import 'package:ezbiz/modules/supplier/views/supplier_detail_page.dart';
import 'package:ezbiz/modules/supplier/controllers/supplier_controller.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

// Trang danh sách nhà cung cấp - hiển thị, tìm kiếm và quản lý nhà cung cấp
class SupplierListPage extends StatefulWidget {
  const SupplierListPage({super.key});

  @override
  State<SupplierListPage> createState() => _SupplierListPageState();
}

class _SupplierListPageState extends State<SupplierListPage> {
  // Chuỗi tìm kiếm hiện tại
  String searchQuery = "";
  // Controller điều khiển ô tìm kiếm
  final TextEditingController _searchController = TextEditingController();
  // Màu tím chủ đạo
  final Color primaryColor = const Color(0xFF2211C2);

  // Hàm gọi điện thoại cho nhà cung cấp
  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      Get.snackbar("Lỗi", "Không thể thực hiện cuộc gọi",
          backgroundColor: Colors.redAccent, snackPosition: SnackPosition.TOP);
    }
  }

  // Hàm hiển thị hộp thoại xác nhận trước khi xóa nhà cung cấp
  Future<bool?> _confirmDeletion(BuildContext context, String name) async {
    return await Get.dialog<bool>(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Xác nhận xóa"),
        content: Text("Bạn có chắc chắn muốn xóa nhà cung cấp '$name' không?"),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text("Hủy")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Get.back(result: true),
            child: const Text("Xóa"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Nhà Cung Cấp",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.black, size: 20),
          onPressed: () => Get.back(),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: (value) =>
                  setState(() => searchQuery = value.toLowerCase()),
              decoration: InputDecoration(
                hintText: "Tìm tên, SĐT hoặc loại hàng...",
                prefixIcon: Icon(Icons.search, color: primaryColor),
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF2211C2),
        onPressed: () => Get.to(() => const AddSupplierPage()),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: StreamBuilder<List<Supplier>>(
        stream: SupplierController().suppliers,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
                child: CircularProgressIndicator(color: primaryColor));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return _buildEmptyState();
          }

          // Lọc danh sách thông minh: Tên, SĐT, hoặc bất kỳ Category nào trong List
          final suppliers = snapshot.data!.where((s) {
            bool matchesName = s.name.toLowerCase().contains(searchQuery);
            bool matchesPhone = s.phone.contains(searchQuery);
            bool matchesCategory = s.categories
                .any((cat) => cat.toLowerCase().contains(searchQuery));
            return matchesName || matchesPhone || matchesCategory;
          }).toList();

          if (suppliers.isEmpty)
            return const Center(child: Text("Không tìm thấy kết quả"));

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            itemCount: suppliers.length,
            itemBuilder: (context, index) {
              final item = suppliers[index];

              return Dismissible(
                key: Key(item.id),
                direction: DismissDirection.endToStart,
                confirmDismiss: (direction) =>
                    _confirmDeletion(context, item.name),
                background: Container(
                  margin: const EdgeInsets.only(bottom: 15),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 25),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.delete_forever, color: Colors.white, size: 30),
                      Text("Xóa",
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold))
                    ],
                  ),
                ),
                onDismissed: (direction) async {
                  await SupplierController().deleteSupplier(item.id);
                  Get.snackbar("Thành công", "Đã xóa nhà cung cấp ${item.name}",
                      backgroundColor: Colors.black87, colorText: Colors.white);
                },
                child: GestureDetector(
                  onTap: () => Get.to(() => SupplierDetailPage(supplier: item)),
                  child: _buildSupplierCard(item),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.contact_phone_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          const Text("Chưa có nhà cung cấp nào",
              style: TextStyle(color: Colors.grey, fontSize: 16)),
        ],
      ),
    );
  }

  Widget _buildSupplierCard(Supplier item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF9EFFF), width: 2),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: DisplayImage(
                    imageUrl: item.imageUrl,
                    width: 55,
                    height: 55,
                  ),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    // HIỂN THỊ DANH SÁCH CATEGORIES NỐI BẰNG DẤU PHẨY
                    Text(
                      item.categories.isNotEmpty
                          ? item.categories.join(", ")
                          : "Chưa phân loại",
                      style: TextStyle(
                          color: primaryColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                style: IconButton.styleFrom(
                    backgroundColor: Colors.green.withOpacity(0.1)),
                icon: const Icon(Icons.phone, color: Colors.green, size: 22),
                onPressed: () => _makePhoneCall(item.phone),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: Color(0xFFEEEEEE)),
          ),
          _buildInfoRow(Icons.email_outlined, "Liên hệ:",
              "${item.phone} • ${item.email}"),
          const SizedBox(height: 8),
          _buildInfoRow(
            Icons.account_balance_wallet_outlined,
            "Công nợ:",
            NumberFormat.currency(locale: 'vi_VN', symbol: '₫')
                .format(item.debt ?? 0),
            valueColor: (item.debt ?? 0) > 0 ? Colors.redAccent : Colors.green,
            isBold: true,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value,
      {bool isBold = false, Color? valueColor}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(color: Colors.black54, fontSize: 13)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: valueColor ?? Colors.black87,
              fontSize: 14,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
