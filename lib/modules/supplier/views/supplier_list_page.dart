import 'package:ezbiz/models/supplier_model.dart';
import 'package:ezbiz/modules/supplier/views/add_supplier_page.dart';
import 'package:ezbiz/modules/supplier/views/supplier_detail_page.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:ezbiz/modules/warehouse/widgets/display_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

class SupplierListPage extends StatelessWidget {
  const SupplierListPage({super.key});

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      Get.snackbar("Lỗi", "Không thể thực hiện cuộc gọi");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Nhà Cung Cấp",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF2211C2),
        onPressed: () => Get.to(() => const AddSupplierPage()),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: StreamBuilder<List<Supplier>>(
        stream: DatabaseService().suppliers,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.isEmpty)
            return const Center(child: Text("Chưa có nhà cung cấp nào"));

          final suppliers = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: suppliers.length,
            itemBuilder: (context, index) {
              final item = suppliers[index];

              // --- BẮT ĐẦU PHẦN TRƯỢT ĐỂ XÓA ---
              return Dismissible(
                key: Key(item.id), // Khóa duy nhất cho mỗi phần tử
                direction: DismissDirection
                    .endToStart, // Chỉ cho phép trượt từ phải sang trái

                // Giao diện nền khi trượt
                background: Container(
                  margin: const EdgeInsets.only(bottom: 15),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 25),
                  child: const Icon(Icons.delete_sweep,
                      color: Colors.white, size: 35),
                ),

                // Xác nhận trước khi xóa
                // confirmDismiss: (direction) async {
                //   return await Get.defaultDialog(
                //     title: "Xác nhận xóa",
                //     middleText:
                //         "Bạn có chắc chắn muốn xóa nhà cung cấp '${item.name}' không?",
                //     textConfirm: "Xóa",
                //     textCancel: "Hủy",
                //     confirmTextColor: Colors.white,
                //     buttonColor: Colors.red,
                //     onConfirm: () => Get.back(result: true),
                //     onCancel: () => Get.back(result: false),
                //   );
                // },

                // Thực hiện xóa sau khi xác nhận
                onDismissed: (direction) async {
                  await DatabaseService().deleteSupplier(item.id);
                  Get.snackbar("Thành công", "Đã xóa nhà cung cấp",
                      backgroundColor: Colors.green, colorText: Colors.white);
                },

                child: Card(
                  margin: const EdgeInsets.only(bottom: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                  elevation: 2,
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(10),
                    onTap: () =>
                        Get.to(() => SupplierDetailPage(supplier: item)),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: DisplayImage(
                          imageUrl: item.imageUrl, width: 60, height: 60),
                    ),
                    title: Text(item.name,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(item.phone,
                        style: const TextStyle(color: Colors.grey)),
                    trailing: IconButton(
                      icon: const Icon(Icons.phone, color: Colors.green),
                      onPressed: () => _makePhoneCall(item.phone),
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
}
