# Hướng dẫn tích hợp Sơ đồ bàn F&B lên Flutter (Client Integration Guide)

Tài liệu này hướng dẫn cách tích hợp các API quản lý bàn phục vụ F&B từ Backend lên ứng dụng Flutter (sử dụng GetX).

---

## 1. Định nghĩa Dart Model (`fnb_table_model.dart`)

Tạo file model đại diện cho dữ liệu bàn và thông tin đơn hàng đang hoạt động trên bàn đó:

```dart
class FnbTableActiveOrder {
  final String orderCode;
  final double totalAmount;
  final int itemCount;
  final DateTime createdAt;

  FnbTableActiveOrder({
    required this.orderCode,
    required this.totalAmount,
    required this.itemCount,
    required this.createdAt,
  });

  factory FnbTableActiveOrder.fromJson(Map<String, dynamic> json) {
    return FnbTableActiveOrder(
      orderCode: json['orderCode'] ?? '',
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      itemCount: json['itemCount'] ?? 0,
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt']) 
          : DateTime.now(),
    );
  }
}

class FnbTable {
  final String id;
  final String sellerId;
  final String name;
  final int seatCount;
  final int status; // 0: Trống, 1: Có khách, 2: Đặt trước
  final String? activeOrderId;
  final FnbTableActiveOrder? activeOrder;

  FnbTable({
    required this.id,
    required this.sellerId,
    required this.name,
    required this.seatCount,
    required this.status,
    this.activeOrderId,
    this.activeOrder,
  });

  factory FnbTable.fromJson(Map<String, dynamic> json) {
    return FnbTable(
      id: json['id'] ?? '',
      sellerId: json['sellerId'] ?? '',
      name: json['name'] ?? '',
      seatCount: json['seatCount'] ?? 4,
      status: json['status'] ?? 0,
      activeOrderId: json['activeOrderId'],
      activeOrder: json['activeOrder'] != null
          ? FnbTableActiveOrder.fromJson(json['activeOrder'])
          : null,
    );
  }
}
```

---

## 2. Xây dựng Service gọi API (`fnb_table_service.dart`)

Thêm các hàm kết nối API vào Service của bạn:

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'fnb_table_model.dart';

class FnbTableService {
  Future<Map<String, String>> _getHeaders() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken",
    };
  }

  // 1. Lấy sơ đồ danh sách bàn
  Future<List<FnbTable>> fetchTables() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/tables"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
        return data.map((json) => FnbTable.fromJson(json)).toList();
      }
    } catch (e) {
      print("Lỗi fetchTables: $e");
    }
    return [];
  }

  // 2. Chuyển bàn (Bàn A -> Bàn B)
  Future<FnbTable?> moveTable(String sourceTableId, String targetTableId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/tables/$sourceTableId/move"),
        headers: headers,
        body: jsonEncode({"targetTableId": targetTableId}),
      );
      if (response.statusCode == 200) {
        return FnbTable.fromJson(jsonDecode(utf8.decode(response.bodyBytes)));
      }
    } catch (e) {
      print("Lỗi moveTable: $e");
    }
    return null;
  }

  // 3. Ghép bàn (Gộp Bàn A vào Bàn B)
  Future<bool> mergeTable(String sourceTableId, String targetTableId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/tables/$sourceTableId/merge"),
        headers: headers,
        body: jsonEncode({"targetTableId": targetTableId}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi mergeTable: $e");
    }
    return false;
  }

  // 4. Tạo bàn mới
  Future<FnbTable?> createTable(String name, int seatCount) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/tables"),
        headers: headers,
        body: jsonEncode({"name": name, "seatCount": seatCount}),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return FnbTable.fromJson(jsonDecode(utf8.decode(response.bodyBytes)));
      }
    } catch (e) {
      print("Lỗi createTable: $e");
    }
    return null;
  }
}
```

---

## 3. Đồng bộ hóa GetX Controller (`fnb_table_controller.dart`)

Xây dựng controller quản lý trạng thái sơ đồ bàn, tự động lắng nghe Socket:

```dart
import 'package:get/get.dart';
import 'fnb_table_model.dart';
import 'fnb_table_service.dart';

class FnbTableController extends GetxController {
  final FnbTableService _service = FnbTableService();

  final RxList<FnbTable> tables = <FnbTable>[].obs;
  final RxBool isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadTables();
    
    // ĐĂNG KÝ WEBSOCKET (Giả định bạn đã có SocketManager chung)
    // Tự động load lại sơ đồ bàn khi nhận event "fnb_tables_updated"
    /*
    SocketManager.to.on("fnb_tables_updated", (_) {
      loadTables();
    });
    */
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

  Future<void> moveTable(String sourceId, String targetId) async {
    isLoading.value = true;
    final result = await _service.moveTable(sourceId, targetId);
    if (result != null) {
      Get.snackbar("Thành công", "Đã di chuyển bàn thành công");
      loadTables();
    } else {
      Get.snackbar("Lỗi", "Không thể chuyển bàn. Vui lòng thử lại!");
    }
    isLoading.value = false;
  }

  Future<void> mergeTable(String sourceId, String targetId) async {
    isLoading.value = true;
    final success = await _service.mergeTable(sourceId, targetId);
    if (success) {
      Get.snackbar("Thành công", "Đã ghép bàn thành công");
      loadTables();
    } else {
      Get.snackbar("Lỗi", "Không thể ghép bàn. Vui lòng thử lại!");
    }
    isLoading.value = false;
  }
}
```

---

## 4. Tích hợp giao diện Sơ đồ bàn (Dine In UI)

Trong màn hình [dine_in_checkout_page.dart](file:///g:/DMT/App_EzBiz_HKD_2025_2026/lib/modules/fnb/checkout/views/dine_in_checkout_page.dart), thay thế danh sách bàn mock bằng dữ liệu từ `FnbTableController`:

```dart
// Ví dụ hiển thị màu sắc bàn theo trạng thái số nguyên:
Color getTableColor(int status) {
  switch (status) {
    case 1:
      return Colors.redAccent.withOpacity(0.1); // Có khách
    case 2:
      return Colors.orangeAccent.withOpacity(0.1); // Đặt trước
    case 0:
    default:
      return Colors.green.withOpacity(0.08); // Bàn trống
  }
}

Color getTableBorderColor(int status) {
  switch (status) {
    case 1:
      return Colors.redAccent;
    case 2:
      return Colors.orangeAccent;
    case 0:
    default:
      return Colors.grey.shade200;
  }
}
```
