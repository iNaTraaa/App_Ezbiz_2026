import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/fnb/table/models/fnb_table_model.dart';

class FnbTableService {
  Future<Map<String, String>> _getHeaders() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken",
    };
  }

  // Lấy sơ đồ danh sách bàn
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

  // Chuyển bàn (Bàn A -> Bàn B)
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

  // Ghép bàn (Gộp Bàn A vào Bàn B)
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

  // Tách bàn ghép
  Future<bool> unmergeTable(String tableId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/tables/$tableId/unmerge"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi unmergeTable: $e");
    }
    return false;
  }

  // Tạo bàn mới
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

  // Giải phóng bàn (Trở về status = 0)
  Future<bool> releaseTable(String tableId, {bool forceCancelOrder = true}) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/tables/$tableId/release"),
        headers: headers,
        body: jsonEncode({"forceCancelOrder": forceCancelOrder}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi releaseTable: $e");
    }
    return false;
  }
}
