import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/category/models/category_model.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class CategoryService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  // Lấy danh sách danh mục 
  static Future<List<Category>> getCategories() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/categories"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => Category.fromMap(json, json['id'] ?? '')).toList();
      }
    } catch (e) {
      print("Lỗi lấy danh mục: $e");
    }
    return [];
  }

  // Thêm mới danh mục
  static Future<bool> addCategory(String name) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/categories"),
        headers: headers,
        body: jsonEncode({"name": name}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi thêm danh mục: $e");
      return false;
    }
  }

  // Cập nhật thông tin danh mục
  static Future<bool> updateCategory(Category category) async {
    try {
      final headers = await _getHeaders();
      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/categories/${category.id}"),
        headers: headers,
        body: jsonEncode({"name": category.name}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi cập nhật danh mục: $e");
      return false;
    }
  }

  // Xóa danh mục
  static Future<bool> deleteCategory(String id) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/categories/$id"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi xóa danh mục: $e");
      return false;
    }
  }

  // Lấy thống kê số lượng sản phẩm trong từng danh mục
  static Future<Map<String, int>> getCategoryCounts() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/categories/counts"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return data.map((key, value) => MapEntry(key, int.parse(value.toString())));
      }
    } catch (e) {
      print("Lỗi lấy thống kê danh mục: $e");
    }
    return {};
  }

  // Lấy chi tiết danh mục theo ID
  static Future<Category?> getCategoryById(String id) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/categories/$id"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return Category.fromMap(data, data['id'] ?? '');
      }
    } catch (e) {
      print("Lỗi lấy chi tiết danh mục: $e");
    }
    return null;
  }
}
