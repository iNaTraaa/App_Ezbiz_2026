import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/fnb/table/controllers/fnb_table_controller.dart';
import 'package:ezbiz/modules/fnb/table/models/fnb_table_model.dart';
import 'package:ezbiz/modules/fnb/menu/controllers/food_item_controller.dart';
import 'package:ezbiz/modules/fnb/checkout/views/dine_in_checkout_page.dart';
import 'package:ezbiz/modules/fnb/checkout/views/fnb_payment_page.dart';

class DineInTablePage extends StatelessWidget {
  const DineInTablePage({super.key});

  final Color primaryColor = const Color(0xFF2211C2);
  final Color lightBgColor = const Color(0xFFF8F9FD);

  String _formatCurrency(double amount) {
    return NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(amount);
  }

  // Hàm tạo màu nhóm ngẫu nhiên theo Hash cố định (Deterministic HSL Color Generator)
  Color _getGroupColor(String groupKey) {
    if (groupKey.isEmpty) return const Color(0xFF6366F1);
    final int hash = groupKey.hashCode.abs();
    // Góc Golden Ratio (137.5 độ) giúp các nhóm ghép có màu sắc khác biệt hoàn toàn
    final double hue = (hash * 137.5) % 360.0;
    return HSLColor.fromAHSL(1.0, hue, 0.75, 0.38).toColor();
  }

  // Lấy key đại diện cho nhóm ghép của bàn
  String _getGroupKey(FnbTable table) {
    if (table.mergedTableNames != null && table.mergedTableNames!.isNotEmpty) {
      return table.id; // Bàn chính
    }
    if (table.parentTableId != null && table.parentTableId!.isNotEmpty) {
      return table.parentTableId!; // Bàn phụ (dùng chung ID của bàn chính)
    }
    return '';
  }

  // Format tên bàn hiển thị (Ví dụ: Bàn: 1 + 2)
  String _getDisplayTableName(FnbTable table) {
    String baseName = table.name;
    if (baseName.toLowerCase().startsWith("bàn ")) {
      baseName = baseName.replaceFirst(RegExp(r'^[Bb]àn\s+'), 'Bàn: ');
    } else if (!baseName.toLowerCase().startsWith("bàn:")) {
      baseName = "Bàn: $baseName";
    }

    if (table.mergedTableNames != null && table.mergedTableNames!.isNotEmpty) {
      final childNumbers = table.mergedTableNames!.map((name) {
        final digits = name.replaceAll(RegExp(r'[^0-9]'), '');
        return digits.isNotEmpty ? digits : name;
      }).join(', ');
      return "$baseName + $childNumbers";
    }
    return baseName;
  }

  // Chọn màu nền cho trạng thái bàn
  Color getTableColor(FnbTable table, bool hasLocalCart) {
    if (hasLocalCart) {
      return primaryColor.withOpacity(0.08);
    }
    if (table.parentTableId != null && table.parentTableId!.isNotEmpty) {
      return Colors.grey.shade100; // Bàn phụ làm mờ nền xám
    }
    if (table.mergedTableNames != null && table.mergedTableNames!.isNotEmpty) {
      return const Color(0xFFFFF3E0); // Bàn chính màu cam nhạt nổi bật
    }
    switch (table.status) {
      case 1:
        return Colors.redAccent.withOpacity(0.08); // Có khách
      case 2:
        return Colors.orangeAccent.withOpacity(0.08); // Đặt trước
      case 0:
      default:
        return Colors.white; // Bàn trống
    }
  }

  // Chọn màu viền cho trạng thái bàn
  Color getTableBorderColor(FnbTable table, bool hasLocalCart) {
    if (hasLocalCart) {
      return primaryColor;
    }
    if (table.parentTableId != null && table.parentTableId!.isNotEmpty) {
      return Colors.grey.shade300; // Bàn phụ viền xám
    }
    if (table.mergedTableNames != null && table.mergedTableNames!.isNotEmpty) {
      return Colors.deepOrange; // Bàn chính viền cam đậm nổi bật
    }
    switch (table.status) {
      case 1:
        return Colors.redAccent;
      case 2:
        return Colors.orangeAccent;
      case 0:
      default:
        return const Color(0xFF22C55E); // Green border cho bàn trống
    }
  }

  // Text trạng thái và thông tin giỏ hàng
  Widget _buildTableStatusText(
      FnbTable table, int localCount, double localTotal) {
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

    // Trường hợp bàn phụ ghép vào bàn khác
    if (table.parentTableId != null && table.parentTableId!.isNotEmpty) {
      String pName = table.parentTableName ?? 'bàn chính';
      if (pName.toLowerCase().startsWith("bàn ")) {
        pName = pName.replaceFirst(RegExp(r'^[Bb]àn\s+'), 'Bàn: ');
      } else if (!pName.toLowerCase().startsWith("bàn:") && pName != 'bàn chính') {
        pName = "Bàn: $pName";
      }
      return Text(
        "Đã ghép vào $pName",
        style: TextStyle(
          fontSize: 10,
          color: Colors.grey.shade700,
          fontWeight: FontWeight.bold,
        ),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    if (table.status == 1 && table.activeOrder != null) {
      return Text(
        "Đã gọi: ${table.activeOrder!.itemCount} món\n${_formatCurrency(table.activeOrder!.totalAmount)}",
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
          style: TextStyle(
              fontSize: 10,
              color: Colors.redAccent,
              fontWeight: FontWeight.w500),
          textAlign: TextAlign.center,
        );
      case 2:
        return const Text(
          "Đã đặt trước",
          style: TextStyle(
              fontSize: 10,
              color: Colors.orangeAccent,
              fontWeight: FontWeight.w500),
          textAlign: TextAlign.center,
        );
      case 0:
      default:
        return Text(
          "Bàn trống",
          style: TextStyle(
              fontSize: 10,
              color: Colors.green[700],
              fontWeight: FontWeight.normal),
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
          style: TextStyle(
              color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
        ),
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
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatusIndicator(const Color(0xFF22C55E), "Trống"),
                  _buildStatusIndicator(Colors.redAccent, "Có khách"),
                  _buildStatusIndicator(Colors.deepOrange, "Bàn chính"),
                  _buildStatusIndicator(Colors.grey, "Bàn phụ"),
                  _buildStatusIndicator(primaryColor, "Giỏ hàng"),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFECEFF1)),

            // Nội dung danh sách bàn
            Expanded(
              child: Obx(() {
                if (tableController.isLoading.value &&
                    tableController.tables.isEmpty) {
                  return _buildShimmerTableGrid();
                }

                if (tableController.tables.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.table_restaurant_outlined,
                            size: 70, color: Colors.grey[300]),
                        const SizedBox(height: 16),
                        const Text(
                          "Chưa có bàn nào được tạo",
                          style: TextStyle(color: Colors.grey, fontSize: 15),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () =>
                              _showAddTableDialog(context, tableController),
                          icon: const Icon(Icons.add, color: Colors.white),
                          label: const Text("Tạo bàn đầu tiên",
                              style: TextStyle(color: Colors.white)),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor),
                        )
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => tableController.loadTables(),
                  child: GridView.builder(
                    clipBehavior: Clip.none,
                    padding: const EdgeInsets.all(20),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 0.92,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: tableController.tables.length,
                    itemBuilder: (context, index) {
                      final table = tableController.tables[index];

                      return Obx(() {
                        final localCount =
                            foodController.getCartItemCountForTable(table.name);
                        final localTotal = foodController
                            .getCartTotalAmountForTable(table.name);
                        final hasLocalCart = localCount > 0;

                        return DragTarget<FnbTable>(
                          onWillAcceptWithDetails: (details) =>
                              details.data.id != table.id,
                          onAcceptWithDetails: (details) {
                            _showConfirmMergeDialog(
                                context, details.data, table, tableController);
                          },
                          builder: (context, candidateData, rejectedData) {
                            final isHovered = candidateData.isNotEmpty;

                            return LongPressDraggable<FnbTable>(
                              data: table,
                              feedback: Material(
                                color: Colors.transparent,
                                child: Container(
                                  width: 90,
                                  height: 90,
                                  decoration: BoxDecoration(
                                    color: primaryColor.withOpacity(0.9),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: const [
                                      BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 10,
                                          offset: Offset(0, 4))
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.table_restaurant,
                                          color: Colors.white, size: 28),
                                      const SizedBox(height: 4),
                                      Text(
                                        table.name,
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.3,
                                child: _buildTableCardContent(
                                    context,
                                    table,
                                    tableController,
                                    foodController,
                                    hasLocalCart,
                                    localCount,
                                    localTotal,
                                    isHovered),
                              ),
                              child: _buildTableCardContent(
                                  context,
                                  table,
                                  tableController,
                                  foodController,
                                  hasLocalCart,
                                  localCount,
                                  localTotal,
                                  isHovered),
                            );
                          },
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

  // Card bàn đơn lẻ
  Widget _buildTableCardContent(
    BuildContext context,
    FnbTable table,
    FnbTableController tableController,
    FoodItemController foodController,
    bool hasLocalCart,
    int localCount,
    double localTotal,
    bool isHovered,
  ) {
    final isChild = table.parentTableId != null && table.parentTableId!.isNotEmpty;
    final isMain = table.mergedTableNames != null && table.mergedTableNames!.isNotEmpty;
    final displayName = _getDisplayTableName(table);

    return Stack(
      children: [
        GestureDetector(
          onTap: () {
            if (isChild) {
              Get.snackbar(
                "Thông báo",
                "${table.name} đã được ghép vào ${table.parentTableName ?? 'bàn chính'}. Vui lòng chọn ${table.parentTableName ?? 'bàn chính'} để gọi món!",
                backgroundColor: Colors.grey.shade800,
                colorText: Colors.white,
                margin: const EdgeInsets.all(15),
                duration: const Duration(seconds: 2),
              );
              return;
            }
            foodController.selectedTable.value = table.name;
            Get.to(() => const DineInCheckoutPage())?.then((_) {
              tableController.loadTables();
            });
          },
          child: AnimatedContainer(
            width: double.infinity,
            height: double.infinity,
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: isHovered
                  ? Colors.amber.shade100
                  : getTableColor(table, hasLocalCart),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isHovered
                    ? Colors.amber.shade800
                    : getTableBorderColor(table, hasLocalCart),
                width: isHovered
                    ? 3.0
                    : ((hasLocalCart || isMain || table.status != 0)
                        ? 2.0
                        : 1.0),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.01),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                )
              ],
            ),
            child: Opacity(
              opacity: isChild ? 0.55 : 1.0, // Làm mờ hoàn toàn bàn phụ
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.table_restaurant_rounded,
                    color: hasLocalCart
                        ? primaryColor
                        : (isChild
                            ? Colors.grey.shade600
                            : (isMain
                                ? Colors.deepOrange
                                : (table.status == 1
                                    ? Colors.redAccent
                                    : (table.status == 2
                                        ? Colors.orangeAccent
                                        : Colors.grey[600])))),
                    size: 26,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    displayName,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: isMain
                          ? Colors.deepOrange
                          : (hasLocalCart ? primaryColor : Colors.black87),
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
                onPressed: () => _showTableActions(
                    context, table, tableController, foodController),
              ),
            ),
          ),
        ),
      ],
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
        Text(text,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.black54)),
      ],
    );
  }

  // Dialog thêm bàn mới
  void _showAddTableDialog(
      BuildContext context, FnbTableController controller) {
    final nameController = TextEditingController();
    final seatController = TextEditingController(text: "4");

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Tạo bàn mới",
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: "Tên bàn",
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
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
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
                    backgroundColor: Colors.amber.shade800,
                    colorText: Colors.white);
              }
            },
            child: const Text("Tạo bàn", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Trình đơn tác vụ cho bàn
  void _showTableActions(BuildContext context, FnbTable table,
      FnbTableController controller, FoodItemController foodController) {
    final isChild = table.parentTableId != null && table.parentTableId!.isNotEmpty;
    final isMain = table.mergedTableNames != null && table.mergedTableNames!.isNotEmpty;
    final isOccupied = table.status == 1;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          "Tùy chọn cho ${table.name}",
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        if (isChild)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              "📌 Bàn phụ - Ghép vào ${table.parentTableName ?? 'bàn chính'}",
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.purple.shade700,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        if (isMain)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              "Bàn chính (Đang ghép cùng bàn: ${table.mergedTableNames!.join(', ')})",
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.deepOrange,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading:
                        Icon(Icons.shopping_basket_rounded, color: primaryColor),
                    title: Text(
                        isOccupied ? "Gọi thêm món" : "Bắt đầu gọi món"),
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
                      leading:
                          const Icon(Icons.list_alt_rounded, color: Colors.blue),
                      title: const Text("Xem các món đã đặt"),
                      onTap: () {
                        Navigator.pop(context);
                        _showBottomSheetDrawer(
                            context, table, "view", controller, foodController);
                      },
                    ),
                    ListTile(
                      leading:
                          const Icon(Icons.payment_rounded, color: Colors.green),
                      title: const Text("Thanh toán hóa đơn"),
                      onTap: () {
                        Navigator.pop(context);
                        _showBottomSheetDrawer(
                            context, table, "pay", controller, foodController);
                      },
                    ),
                    ListTile(
                      leading:
                          const Icon(Icons.move_up_rounded, color: Colors.blue),
                      title: const Text("Chuyển bàn"),
                      onTap: () {
                        Navigator.pop(context);
                        _showMoveTableDialog(context, table, controller);
                      },
                    ),
                  ],
                  ListTile(
                    leading: const Icon(Icons.merge_type_rounded,
                        color: Colors.deepOrange),
                    title: const Text("Ghép bàn (Gộp hóa đơn)"),
                    onTap: () {
                      Navigator.pop(context);
                      _showMergeTableDialog(context, table, controller);
                    },
                  ),
                  if (isChild || isMain)
                    ListTile(
                      leading: const Icon(Icons.call_split_rounded,
                          color: Colors.redAccent),
                      title: Text(isChild
                          ? "Tách ${table.name} khỏi ${table.parentTableName ?? 'bàn chính'}"
                          : "Tách tất cả bàn ghép phụ"),
                      onTap: () {
                        Navigator.pop(context);
                        _showUnmergeConfirmationDialog(context, table, controller);
                      },
                    ),
                  if (isOccupied || isChild)
                    ListTile(
                      leading: const Icon(Icons.cancel_outlined,
                          color: Colors.redAccent),
                      title: Text(
                        "Đóng bàn ${table.name} (Clear bàn trống)",
                        style: const TextStyle(
                            color: Colors.redAccent, fontWeight: FontWeight.bold),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _showCloseTableConfirmationDialog(
                            context, table, controller);
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.close, color: Colors.grey),
                    title: const Text("Đóng"),
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Dialog chọn bàn để di chuyển
  void _showMoveTableDialog(BuildContext context, FnbTable sourceTable,
      FnbTableController controller) {
    // Chỉ di chuyển đến bàn trống (status == 0)
    final availableTables = controller.tables
        .where((t) => t.status == 0 && t.id != sourceTable.id)
        .toList();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text("Chuyển từ ${sourceTable.name} đến bàn",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: availableTables.isEmpty
            ? const SizedBox(
                height: 100,
                child: Center(
                  child: Text("Không có bàn trống nào khả dụng để chuyển.",
                      style: TextStyle(color: Colors.grey),
                      textAlign: TextAlign.center),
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
                      leading: const Icon(Icons.table_restaurant,
                          color: Colors.green),
                      title: Text("Bàn: ${targetTable.name}"),
                      subtitle: Text(
                          "${targetTable.seatCount} ghế - Trạng thái: Trống"),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      onTap: () async {
                        Navigator.pop(context);
                        await controller.moveTable(
                            sourceTable.id, targetTable.id);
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
  void _showMergeTableDialog(BuildContext context, FnbTable sourceTable,
      FnbTableController controller) {
    // Hiển thị danh sách các bàn khác (ngoại trừ chính nó và các bàn phụ ghép vào nó)
    final availableTargetTables = controller.tables
        .where((t) =>
            t.id != sourceTable.id && t.parentTableId != sourceTable.id)
        .toList();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text("Ghép bàn ${sourceTable.name} vào bàn",
            style: const TextStyle(fontWeight: FontWeight.bold)),
        content: availableTargetTables.isEmpty
            ? const SizedBox(
                height: 100,
                child: Center(
                  child: Text("Không có bàn khác khả dụng để ghép.",
                      style: TextStyle(color: Colors.grey),
                      textAlign: TextAlign.center),
                ),
              )
            : SizedBox(
                width: double.maxFinite,
                height: 250,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: availableTargetTables.length,
                  itemBuilder: (context, index) {
                    final targetTable = availableTargetTables[index];
                    final isTargetOccupied = targetTable.status == 1;

                    return ListTile(
                      leading: Icon(Icons.table_restaurant,
                          color: isTargetOccupied
                              ? Colors.redAccent
                              : Colors.green),
                      title: Text("Bàn: ${targetTable.name}"),
                      subtitle: Text(
                          "${targetTable.seatCount} ghế - Trạng thái: ${isTargetOccupied ? 'Có khách' : 'Trống'}"),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      onTap: () {
                        Navigator.pop(context);
                        _showConfirmMergeDialog(
                            context, sourceTable, targetTable, controller);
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

  // Dialog xác nhận ghép bàn
  void _showConfirmMergeDialog(
    BuildContext context,
    FnbTable sourceTable,
    FnbTable targetTable,
    FnbTableController controller,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.merge_type_rounded, color: Colors.deepOrange),
            SizedBox(width: 8),
            Text("Xác nhận ghép bàn",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(
          "Bạn có muốn ghép bàn ${sourceTable.name} vào bàn ${targetTable.name} không?\n\nĐơn hàng và món đã gọi sẽ tự động gộp chung vào ${targetTable.name}.",
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepOrange,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(context);
              await controller.mergeTable(sourceTable.id, targetTable.id);
            },
            child:
                const Text("Đồng ý", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Dialog xác nhận tách bàn
  void _showUnmergeConfirmationDialog(
    BuildContext context,
    FnbTable table,
    FnbTableController controller,
  ) {
    final isChild =
        table.parentTableId != null && table.parentTableId!.isNotEmpty;
    final title =
        isChild ? "Tách bàn ${table.name}" : "Tách tất cả bàn ghép phụ";
    final content = isChild
        ? "Bạn có chắc chắn muốn tách ${table.name} khỏi ${table.parentTableName}?\n\nBàn ${table.name} sẽ trở về bàn trống. Toàn bộ hóa đơn hiện tại vẫn thuộc về ${table.parentTableName}."
        : "Bạn có chắc chắn muốn tách tất cả các bàn phụ (${table.mergedTableNames?.join(', ')}) khỏi ${table.name}?\n\nCác bàn phụ sẽ chuyển về bàn trống.";

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.call_split_rounded, color: Colors.orange),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(content, style: const TextStyle(fontSize: 14)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(context);
              await controller.unmergeTable(table.id);
            },
            child: const Text("Xác nhận tách",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Dialog xác nhận đóng bàn (Clear bàn trống)
  void _showCloseTableConfirmationDialog(
    BuildContext context,
    FnbTable table,
    FnbTableController controller,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            const SizedBox(width: 8),
            Text("Xác nhận đóng ${table.name}",
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(
          "Bạn có chắc chắn muốn đóng bàn ${table.name}?\n\nĐơn hàng hiện tại sẽ bị hủy và giải phóng ${table.name} thành bàn trống.",
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Hủy"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(context);
              await controller.closeTable(table);
            },
            child: const Text("Đóng bàn",
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // Trượt Bottom Sheet hiển thị hóa đơn thanh toán hoặc xem đơn hàng từ dưới lên
  void _showBottomSheetDrawer(
    BuildContext context,
    FnbTable table,
    String mode,
    FnbTableController controller,
    FoodItemController foodController,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: _BottomSheetContent(
            table: table,
            mode: mode,
            controller: controller,
            foodController: foodController,
            formatCurrency: _formatCurrency,
          ),
        );
      },
    );
  }

  // Lưới thẻ Shimmer Skeleton hiển thị khi đang tải danh sách bàn
  Widget _buildShimmerTableGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 0.92,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: 9, // Giả lập 9 ô bàn shimmer
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade100, width: 1.0),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              ShimmerPlaceholder(width: 40, height: 40, borderRadius: 20),
              SizedBox(height: 10),
              ShimmerPlaceholder(width: 50, height: 12, borderRadius: 4),
              SizedBox(height: 6),
              ShimmerPlaceholder(width: 30, height: 10, borderRadius: 3),
            ],
          ),
        );
      },
    );
  }
}

// Widget Stateful bọc nội dung Bottom Sheet để giữ vững State (Future) tránh bị re-render khi kéo (drag/scroll)
class _BottomSheetContent extends StatefulWidget {
  final FnbTable table;
  final String mode;
  final FnbTableController controller;
  final FoodItemController foodController;
  final String Function(double) formatCurrency;

  const _BottomSheetContent({
    required this.table,
    required this.mode,
    required this.controller,
    required this.foodController,
    required this.formatCurrency,
  });

  @override
  State<_BottomSheetContent> createState() => _BottomSheetContentState();
}

class _BottomSheetContentState extends State<_BottomSheetContent> {
  late Future<Map<String, dynamic>?> _orderDetailsFuture;

  @override
  void initState() {
    super.initState();
    _orderDetailsFuture =
        widget.foodController.getOrderDetails(widget.table.activeOrderId ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = const Color(0xFF2211C2);
    final isPayMode = widget.mode == "pay";

    return FutureBuilder<Map<String, dynamic>?>(
      future: _orderDetailsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildShimmerOrderDetails();
        }
        if (snapshot.hasError || !snapshot.hasData || snapshot.data == null) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: Colors.redAccent, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    "Không thể tải chi tiết hóa đơn.\nVui lòng đóng panel và thử lại!",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.redAccent, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Đóng"),
                  )
                ],
              ),
            ),
          );
        }

        final orderData = snapshot.data!;
        final orderCode = orderData['orderCode'] ?? '';
        final totalAmount =
            (orderData['totalAmount'] as num?)?.toDouble() ?? 0.0;
        final items = orderData['items'] as List<dynamic>? ?? [];

        final displayName = (widget.table.mergedTableNames != null &&
                widget.table.mergedTableNames!.isNotEmpty)
            ? "${widget.table.name} + ${widget.table.mergedTableNames!.join(' + ')}"
            : ((widget.table.parentTableName != null &&
                    widget.table.parentTableName!.isNotEmpty)
                ? "${widget.table.parentTableName} + ${widget.table.name}"
                : widget.table.name);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            // Thanh kéo drag handle
            Center(
              child: Container(
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isPayMode
                              ? "Thanh toán hóa đơn"
                              : "Chi tiết đơn hàng",
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Bàn $displayName",
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.black87),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 24),
                    onPressed: () => Navigator.pop(context),
                  )
                ],
              ),
            ),
            const Divider(height: 1),

            // Info Bar (Mã đơn & Giờ)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Mã đơn:",
                          style: TextStyle(color: Colors.grey, fontSize: 13)),
                      Text(orderCode,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Trạng thái:",
                          style: TextStyle(color: Colors.grey, fontSize: 13)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          "Chờ thanh toán",
                          style: TextStyle(
                              color: Colors.orange,
                              fontWeight: FontWeight.bold,
                              fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Items list
            Expanded(
              child: items.isEmpty
                  ? const Center(
                      child: Text("Không có món ăn nào.",
                          style: TextStyle(color: Colors.grey)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(20),
                      itemCount: items.length,
                      itemBuilder: (context, idx) {
                        final item = items[idx];
                        final name = item['foodItemName'] ?? '';
                        final qty = item['quantity'] ?? 0;
                        final price =
                            (item['price'] as num?)?.toDouble() ?? 0.0;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "x$qty  •  ${widget.formatCurrency(price)}",
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[600]),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.formatCurrency(price * qty),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            const Divider(height: 1),

            // Summary and Action Button
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              color: Colors.grey[50],
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Tổng cộng",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.black54),
                      ),
                      Text(
                        widget.formatCurrency(totalAmount),
                        style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: primaryColor,
                            fontSize: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (isPayMode) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        "Thanh toán sẽ giải phóng nhóm bàn ($displayName) về bàn trống.",
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.green.shade800,
                            fontStyle: FontStyle.italic),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          Navigator.pop(context); // Đóng Bottom Sheet
                          Get.to(() => FnbPaymentPage(
                                orderId: widget.table.activeOrderId!,
                                orderCode: orderCode,
                                totalAmount: totalAmount,
                                tableName: displayName,
                                items: items,
                              ));
                        },
                        child: const Text(
                          "TIẾN HÀNH THANH TOÁN",
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14),
                        ),
                      ),
                    ),
                  ]
                  else
                    // Nút đóng xem đơn
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          "ĐÓNG",
                          style: TextStyle(
                              color: Colors.grey[700],
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // Khung Shimmer Skeleton hiển thị khi đang tải chi tiết đơn hàng
  Widget _buildShimmerOrderDetails() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),
          const ShimmerPlaceholder(width: 150, height: 16, borderRadius: 4),
          const SizedBox(height: 15),
          const Divider(),
          const SizedBox(height: 15),
          const ShimmerPlaceholder(width: 100, height: 14, borderRadius: 4),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.builder(
              itemCount: 4,
              itemBuilder: (context, idx) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        ShimmerPlaceholder(
                            width: 120, height: 14, borderRadius: 4),
                        SizedBox(height: 6),
                        ShimmerPlaceholder(
                            width: 60, height: 10, borderRadius: 3),
                      ],
                    ),
                    const ShimmerPlaceholder(
                        width: 70, height: 14, borderRadius: 4),
                  ],
                ),
              ),
            ),
          ),
          const Divider(),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              ShimmerPlaceholder(width: 80, height: 16, borderRadius: 4),
              ShimmerPlaceholder(width: 100, height: 18, borderRadius: 4),
            ],
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

// Widget hiệu ứng Shimmer hoạt họa dùng chung độc lập
class ShimmerPlaceholder extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerPlaceholder({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<ShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
          ),
        );
      },
    );
  }
}
