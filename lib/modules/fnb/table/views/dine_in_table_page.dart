import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/fnb/table/controllers/fnb_table_controller.dart';
import 'package:ezbiz/modules/fnb/table/models/fnb_table_model.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/checkout/views/dine_in_checkout_page.dart';

class DineInTablePage extends StatelessWidget {
  const DineInTablePage({super.key});

  final Color primaryColor = const Color(0xFF2211C2);
  final Color lightBgColor = const Color(0xFFF8F9FD);

  String _formatCurrency(double amount) {
    return NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(amount);
  }

  // Chọn màu nền cho trạng thái bàn
  Color getTableColor(int status, bool hasLocalCart) {
    if (hasLocalCart) {
      return primaryColor.withOpacity(0.08);
    }
    switch (status) {
      case 1:
        return Colors.redAccent.withOpacity(0.08); // Có khách
      case 2:
        return Colors.orangeAccent.withOpacity(0.08); // Đặt trước
      case 0:
      default:
        return Colors.green.withOpacity(0.06); // Bàn trống
    }
  }

  // Chọn màu viền cho trạng thái bàn
  Color getTableBorderColor(int status, bool hasLocalCart) {
    if (hasLocalCart) {
      return primaryColor;
    }
    switch (status) {
      case 1:
        return Colors.redAccent;
      case 2:
        return Colors.orangeAccent;
      case 0:
      default:
        return Colors.grey.shade300;
    }
  }

  // Text trạng thái và thông tin giỏ hàng
  Widget _buildTableStatusText(FnbTable table, int localCount, double localTotal) {
    if (localCount > 0) {
      return Text(
        "Chưa gửi: $localCount món\n${_formatCurrency(localTotal)}",
        style: TextStyle(
          fontSize: 10,
          color: primaryColor,
          fontWeight: FontWeight.bold,
        ),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    if (table.status == 1 && table.activeOrder != null) {
      return Text(
        "Đã gửi: ${table.activeOrder!.itemCount} món\n${_formatCurrency(table.activeOrder!.totalAmount)}",
        style: const TextStyle(
          fontSize: 10,
          color: Colors.redAccent,
          fontWeight: FontWeight.bold,
        ),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    switch (table.status) {
      case 1:
        return const Text(
          "Có khách",
          style: TextStyle(fontSize: 10, color: Colors.redAccent, fontWeight: FontWeight.w500),
          textAlign: TextAlign.center,
        );
      case 2:
        return const Text(
          "Đã đặt trước",
          style: TextStyle(fontSize: 10, color: Colors.orangeAccent, fontWeight: FontWeight.w500),
          textAlign: TextAlign.center,
        );
      case 0:
      default:
        return Text(
          "Bàn trống",
          style: TextStyle(fontSize: 10, color: Colors.green[700], fontWeight: FontWeight.normal),
          textAlign: TextAlign.center,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final FnbTableController tableController = Get.put(FnbTableController());
    final FoodItemController foodController = Get.put(FoodItemController());

    return Scaffold(
      backgroundColor: lightBgColor,
      appBar: AppBar(
        title: const Text(
          "Sơ đồ bàn phục vụ",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black, size: 20),
          onPressed: () => Get.back(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.black),
            onPressed: () => tableController.loadTables(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Status bar chỉ dẫn
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatusIndicator(Colors.green, "Trống"),
                  _buildStatusIndicator(Colors.redAccent, "Có khách"),
                  _buildStatusIndicator(Colors.orangeAccent, "Đặt trước"),
                  _buildStatusIndicator(primaryColor, "Giỏ hàng tạm"),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFECEFF1)),

            // Nội dung danh sách bàn
            Expanded(
              child: Obx(() {
                if (tableController.isLoading.value && tableController.tables.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (tableController.tables.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.table_restaurant_outlined, size: 70, color: Colors.grey[300]),
                        const SizedBox(height: 16),
                        const Text(
                          "Chưa có bàn nào được tạo",
                          style: TextStyle(color: Colors.grey, fontSize: 15),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _showAddTableDialog(context, tableController),
                          icon: const Icon(Icons.add, color: Colors.white),
                          label: const Text("Tạo bàn đầu tiên", style: TextStyle(color: Colors.white)),
                          style: ElevatedButton.styleFrom(backgroundColor: primaryColor),
                        )
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => tableController.loadTables(),
                  child: GridView.builder(
                    padding: const EdgeInsets.all(20),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 0.92,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: tableController.tables.length,
                    itemBuilder: (context, index) {
                      final table = tableController.tables[index];

                      return Obx(() {
                        final localCount = foodController.getCartItemCountForTable(table.name);
                        final localTotal = foodController.getCartTotalAmountForTable(table.name);
                        final hasLocalCart = localCount > 0;

                        return Stack(
                          children: [
                            GestureDetector(
                              onTap: () {
                                foodController.selectedTable.value = table.name;
                                Get.to(() => const DineInCheckoutPage())?.then((_) {
                                  // Tải lại sơ đồ bàn sau khi từ trang đặt món quay lại
                                  tableController.loadTables();
                                });
                              },
                              child: AnimatedContainer(
                                width: double.infinity,
                                height: double.infinity,
                                duration: const Duration(milliseconds: 150),
                                decoration: BoxDecoration(
                                  color: getTableColor(table.status, hasLocalCart),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: getTableBorderColor(table.status, hasLocalCart),
                                    width: (hasLocalCart || table.status != 0) ? 2.0 : 1.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.01),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    )
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.table_restaurant_rounded,
                                      color: hasLocalCart
                                          ? primaryColor
                                          : (table.status == 1
                                              ? Colors.redAccent
                                              : (table.status == 2
                                                  ? Colors.orangeAccent
                                                  : Colors.grey[600])),
                                      size: 28,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      table.name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: hasLocalCart ? primaryColor : Colors.black87,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      "${table.seatCount} ghế",
                                      style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                                    ),
                                    const SizedBox(height: 4),
                                    _buildTableStatusText(table, localCount, localTotal),
                                  ],
                                ),
                              ),
                            ),

                            // Nút 3 chấm cài đặt bàn
                            Positioned(
                              top: 2,
                              right: 2,
                              child: ClipOval(
                                child: Material(
                                  color: Colors.transparent,
                                  child: IconButton(
                                    icon: Icon(Icons.more_vert, size: 16, color: Colors.grey[600]),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    onPressed: () => _showTableActions(context, table, tableController, foodController),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      });
                    },
                  ),
                );
              }),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: primaryColor,
        tooltip: "Thêm bàn mới",
        onPressed: () => _showAddTableDialog(context, tableController),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  // Widget hiển thị ghi chú trạng thái
  Widget _buildStatusIndicator(Color color, String text) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.black54)),
      ],
    );
  }

  // Dialog thêm bàn mới
  void _showAddTableDialog(BuildContext context, FnbTableController controller) {
    final nameController = TextEditingController();
    final seatController = TextEditingController(text: "4");

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Tạo bàn mới", style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: "Tên bàn (ví dụ: Bàn 13)",
                border: OutlineInputBorder(),
              ),
              autofocus: true,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: seatController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: "Số lượng ghế",
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              final name = nameController.text.trim();
              final seats = int.tryParse(seatController.text) ?? 4;
              if (name.isNotEmpty) {
                final success = await controller.createTable(name, seats);
                if (success) {
                  Navigator.pop(context);
                }
              } else {
                Get.snackbar("Cảnh báo", "Vui lòng nhập tên bàn",
                    backgroundColor: Colors.amber.shade800, colorText: Colors.white);
              }
            },
            child: const Text("Tạo bàn", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Trình đơn tác vụ cho bàn
  void _showTableActions(BuildContext context, FnbTable table, FnbTableController controller, FoodItemController foodController) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      builder: (context) {
        final isOccupied = table.status == 1;

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  "Tùy chọn cho ${table.name}",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.shopping_basket_rounded, color: primaryColor),
                title: Text(isOccupied ? "Gọi thêm món / Chi tiết" : "Bắt đầu gọi món"),
                onTap: () {
                  Navigator.pop(context);
                  foodController.selectedTable.value = table.name;
                  Get.to(() => const DineInCheckoutPage())?.then((_) {
                    controller.loadTables();
                  });
                },
              ),
              if (isOccupied) ...[
                ListTile(
                  leading: const Icon(Icons.move_up_rounded, color: Colors.blue),
                  title: const Text("Chuyển bàn"),
                  onTap: () {
                    Navigator.pop(context);
                    _showMoveTableDialog(context, table, controller);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.merge_type_rounded, color: Colors.orange),
                  title: const Text("Ghép bàn (Gộp hóa đơn)"),
                  onTap: () {
                    Navigator.pop(context);
                    _showMergeTableDialog(context, table, controller);
                  },
                ),
              ],
              ListTile(
                leading: const Icon(Icons.close, color: Colors.grey),
                title: const Text("Đóng"),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      },
    );
  }

  // Dialog chọn bàn để di chuyển
  void _showMoveTableDialog(BuildContext context, FnbTable sourceTable, FnbTableController controller) {
    // Chỉ di chuyển đến bàn trống (status == 0)
    final availableTables = controller.tables.where((t) => t.status == 0 && t.id != sourceTable.id).toList();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text("Chuyển từ ${sourceTable.name} đến...", style: const TextStyle(fontWeight: FontWeight.bold)),
        content: availableTables.isEmpty
            ? const SizedBox(
                height: 100,
                child: Center(
                  child: Text("Không có bàn trống nào khả dụng để chuyển.",
                      style: TextStyle(color: Colors.grey), textAlign: TextAlign.center),
                ),
              )
            : SizedBox(
                width: double.maxFinite,
                height: 250,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: availableTables.length,
                  itemBuilder: (context, index) {
                    final targetTable = availableTables[index];
                    return ListTile(
                      leading: const Icon(Icons.table_restaurant, color: Colors.green),
                      title: Text(targetTable.name),
                      subtitle: Text("${targetTable.seatCount} ghế - Trống"),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      onTap: () async {
                        Navigator.pop(context);
                        await controller.moveTable(sourceTable.id, targetTable.id);
                      },
                    );
                  },
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
        ],
      ),
    );
  }

  // Dialog chọn bàn để ghép
  void _showMergeTableDialog(BuildContext context, FnbTable sourceTable, FnbTableController controller) {
    // Chỉ ghép vào bàn đang có khách (status == 1)
    final occupiedTables = controller.tables.where((t) => t.status == 1 && t.id != sourceTable.id).toList();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text("Ghép ${sourceTable.name} vào...", style: const TextStyle(fontWeight: FontWeight.bold)),
        content: occupiedTables.isEmpty
            ? const SizedBox(
                height: 100,
                child: Center(
                  child: Text("Không có bàn khác đang hoạt động để ghép.",
                      style: TextStyle(color: Colors.grey), textAlign: TextAlign.center),
                ),
              )
            : SizedBox(
                width: double.maxFinite,
                height: 250,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: occupiedTables.length,
                  itemBuilder: (context, index) {
                    final targetTable = occupiedTables[index];
                    return ListTile(
                      leading: const Icon(Icons.table_restaurant, color: Colors.redAccent),
                      title: Text(targetTable.name),
                      subtitle: Text("${targetTable.seatCount} ghế - Có khách"),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      onTap: () async {
                        Navigator.pop(context);
                        await controller.mergeTable(sourceTable.id, targetTable.id);
                      },
                    );
                  },
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
        ],
      ),
    );
  }
}
