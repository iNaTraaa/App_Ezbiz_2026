import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/fnb/table/models/fnb_table_model.dart';
import 'package:ezbiz/modules/fnb/table/services/fnb_table_service.dart';
import 'package:ezbiz/modules/fnb/history/services/fnb_order_service.dart';

class FnbTableController extends GetxController {
  final FnbTableService _service = FnbTableService();

  final RxList<FnbTable> tables = <FnbTable>[].obs;
  final RxBool isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadTables();
  }

  Future<void> loadTables() async {
    isLoading.value = true;
    try {
      final list = await _service.fetchTables();
      tables.assignAll(list);
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> createTable(String name, int seatCount) async {
    isLoading.value = true;
    final result = await _service.createTable(name, seatCount);
    isLoading.value = false;
    if (result != null) {
      Get.snackbar(
        "Thành công",
        "Đã tạo bàn '$name' thành công",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      loadTables();
      return true;
    } else {
      Get.snackbar(
        "Lỗi",
        "Không thể tạo bàn mới. Vui lòng thử lại!",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      return false;
    }
  }

  Future<void> moveTable(String sourceId, String targetId) async {
    isLoading.value = true;
    final result = await _service.moveTable(sourceId, targetId);
    if (result != null) {
      Get.snackbar(
        "Thành công",
        "Đã di chuyển bàn thành công",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      loadTables();
    } else {
      Get.snackbar(
        "Lỗi",
        "Không thể chuyển bàn. Vui lòng thử lại!",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
    }
    isLoading.value = false;
  }

  Future<void> mergeTable(String sourceId, String targetId) async {
    isLoading.value = true;
    final success = await _service.mergeTable(sourceId, targetId);
    if (success) {
      Get.snackbar(
        "Thành công",
        "Đã ghép bàn thành công",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      loadTables();
    } else {
      Get.snackbar(
        "Lỗi",
        "Không thể ghép bàn. Vui lòng thử lại!",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
    }
    isLoading.value = false;
  }

  Future<void> unmergeTable(String tableId) async {
    isLoading.value = true;
    final success = await _service.unmergeTable(tableId);
    if (success) {
      Get.snackbar(
        "Thành công",
        "Đã tách bàn ghép thành công",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      loadTables();
    } else {
      Get.snackbar(
        "Lỗi",
        "Không thể tách bàn. Vui lòng thử lại!",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
    }
    isLoading.value = false;
  }

  Future<void> closeTable(FnbTable table) async {
    isLoading.value = true;
    // Gọi API releaseTable chính thức giải phóng bàn về status = 0
    bool success = await _service.releaseTable(table.id, forceCancelOrder: true);
    if (!success && table.activeOrderId != null && table.activeOrderId!.isNotEmpty) {
      // Fallback hủy đơn hàng trực tiếp
      success = await FnbOrderService.updateFnbOrderStatus(
          table.activeOrderId!, 'cancelled');
    } else if (!success && table.isChildMergedTable) {
      // Fallback tách bàn ghép
      success = await _service.unmergeTable(table.id);
    }

    if (success) {
      Get.snackbar(
        "Thành công",
        "Đã đóng bàn và giải phóng ${table.name} thành bàn trống",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      loadTables();
    } else {
      Get.snackbar(
        "Lỗi",
        "Không thể đóng bàn. Vui lòng thử lại!",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
    }
    isLoading.value = false;
  }
}
