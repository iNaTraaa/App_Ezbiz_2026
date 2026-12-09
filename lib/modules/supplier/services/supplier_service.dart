import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/supplier/models/supplier_model.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class SupplierService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  // Lấy danh sách tất cả nhà cung cấp
  static Future<List<Supplier>> getSuppliers() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/suppliers"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => Supplier.fromMap(json, json['id'] ?? '')).toList();
      }
    } catch (e) {
      print("Lỗi lấy danh sách nhà cung cấp: $e");
    }
    return [];
  }

  // Thêm mới nhà cung cấp
  static Future<bool> addSupplier(Supplier supplier) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/suppliers"),
        headers: headers,
        body: jsonEncode(supplier.toMap()),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi thêm nhà cung cấp mới: $e");
      return false;
    }
  }

  // Cập nhật thông tin nhà cung cấp
  static Future<bool> updateSupplier(Supplier supplier) async {
    try {
      final headers = await _getHeaders();
      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/suppliers/${supplier.id}"),
        headers: headers,
        body: jsonEncode(supplier.toMap()),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi cập nhật nhà cung cấp: $e");
      return false;
    }
  }

  // Xóa nhà cung cấp
  static Future<bool> deleteSupplier(String id) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/suppliers/$id"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi xóa nhà cung cấp: $e");
      return false;
    }
  }

  // Lấy chi tiết nhà cung cấp theo ID
  static Future<Supplier?> getSupplierById(String id) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/suppliers/$id"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return Supplier.fromMap(data, data['id'] ?? '');
      }
    } catch (e) {
      print("Lỗi lấy chi tiết nhà cung cấp: $e");
    }
    return null;
  }
}
