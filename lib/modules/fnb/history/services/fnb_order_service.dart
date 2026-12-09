import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import '../models/fnb_order_model.dart';

class FnbOrderService {
  static Future<Map<String, String>> _getHeaders() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken",
    };
  }

  // Lấy danh sách đơn hàng F&B
  static Future<List<FnbOrderModel>> fetchFnbOrders() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/orders"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
        return data.map((json) => FnbOrderModel.fromJson(json)).toList();
      }
    } catch (e) {
      print("Lỗi fetchFnbOrders: $e");
    }
    return [];
  }

  // Cập nhật trạng thái đơn hàng (completed / cancelled)
  static Future<bool> updateFnbOrderStatus(String orderId, String status) async {
    try {
      final headers = await _getHeaders();
      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/orders/$orderId"),
        headers: headers,
        body: jsonEncode({"status": status}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi updateFnbOrderStatus: $e");
    }
    return false;
  }

  // Xoá đơn hàng F&B
  static Future<bool> deleteFnbOrder(String orderId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/orders/$orderId"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi deleteFnbOrder: $e");
    }
    return false;
  }
}
