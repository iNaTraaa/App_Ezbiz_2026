import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';

class TransactionService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  // Lấy lịch sử giao dịch
  static Future<List<InventoryTransaction>> getTransactions() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/transactions"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => InventoryTransaction.fromMap(json, json['id'] ?? '')).toList();
      }
    } catch (e) {
      print("Lỗi lấy danh sách giao dịch: $e");
    }
    return [];
  }

  // Tạo giao dịch kho mới (Nhập/Xuất kho thủ công)
  static Future<bool> createTransaction({
    required String productId,
    required String type,
    required int quantity,
    String note = '',
  }) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/transactions"),
        headers: headers,
        body: jsonEncode({
          "productId": productId,
          "type": type,
          "quantity": quantity,
          "note": note,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi tạo giao dịch kho: $e");
    }
    return false;
  }

  // Xóa giao dịch kho theo ID
  static Future<bool> deleteTransaction(String transactionId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/transactions/$transactionId"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi xóa giao dịch kho: $e");
    }
    return false;
  }
}
