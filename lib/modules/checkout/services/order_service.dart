import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';

class OrderService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  // Lấy danh sách đơn hàng từ FastAPI
  static Future<List<OrderModel>> getOrders() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/orders"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => OrderModel.fromJson(json)).toList();
      }
    } catch (e) {
      print("Lỗi lấy danh sách đơn hàng: $e");
    }
    return [];
  }

  // Tạo đơn hàng mới lên FastAPI
  static Future<String?> createOrder(OrderModel order) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/orders"),
        headers: headers,
        body: jsonEncode(order.toJson()),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['order_id'] as String?;
      }
    } catch (e) {
      print("Lỗi tạo đơn hàng: $e");
    }
    return null;
  }

  // Cập nhật trạng thái đơn hàng (ví dụ: 'completed' hoặc 'cancelled')
  static Future<bool> updateOrderStatus(String orderId, String status) async {
    try {
      final headers = await _getHeaders();
      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/orders/$orderId"),
        headers: headers,
        body: jsonEncode({"status": status}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi cập nhật trạng thái đơn hàng: $e");
    }
    return false;
  }

  // Lấy chi tiết một đơn hàng theo ID
  static Future<OrderModel?> getOrderById(String orderId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/orders/$orderId"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return OrderModel.fromJson(data);
      }
    } catch (e) {
      print("Lỗi lấy thông tin đơn hàng theo ID: $e");
    }
    return null;
  }

  // Lấy chi tiết một đơn hàng theo mã đơn hàng
  static Future<OrderModel?> getOrderByCode(String orderCode) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/orders/code/$orderCode"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return OrderModel.fromJson(data);
      }
    } catch (e) {
      print("Lỗi lấy thông tin đơn hàng theo Mã đơn: $e");
    }
    return null;
  }

  // Xóa đơn hàng khỏi
  static Future<bool> deleteOrder(String orderId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/orders/$orderId"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi xóa đơn hàng: $e");
    }
    return false;
  }

  // Kết nối tới WebSocket để lắng nghe thay đổi đơn hàng realtime
  static Future<WebSocket?> connectWebSocket(
      String sellerId,
      Function(Map<String, dynamic>) onMessage, {
      Function()? onDone,
  }) async {
    try {
      // Chuyển http:// hoặc https:// thành ws:// hoặc wss://
      String wsUrl = AppConfig.baseUrl.replaceAll("http://", "ws://").replaceAll("https://", "wss://");
      final url = "$wsUrl/api/orders/ws/orders/$sellerId";
      
      print(">>> [WebSocket] Đang kết nối tới: $url");
      final socket = await WebSocket.connect(url).timeout(const Duration(seconds: 5));
      
      socket.listen(
        (data) {
          try {
            final Map<String, dynamic> message = jsonDecode(data);
            onMessage(message);
          } catch (e) {
            print(">>> [WebSocket] Lỗi giải mã message: $e");
          }
        },
        onError: (err) {
          print(">>> [WebSocket] Lỗi kết nối: $err");
        },
        onDone: () {
          print(">>> [WebSocket] Kết nối đã đóng.");
          if (onDone != null) onDone();
        },
      );
      return socket;
    } catch (e) {
      print(">>> [WebSocket] Không thể kết nối tới server: $e");
    }
    return null;
  }
}
