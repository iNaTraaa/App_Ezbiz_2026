import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/fnb/menu/models/food_item_model.dart';

class FoodItemService {
  // Hàm trợ giúp lấy Header đã đính kèm Bearer Token từ SharedPreferences
  Future<Map<String, String>> _getHeaders() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken",
    };
  }

  // Lấy danh sách món ăn từ API (hỗ trợ lọc theo category và từ khóa q)
  Future<List<FoodItem>> fetchFoodItems({String? category, String? query}) async {
    try {
      final headers = await _getHeaders();
      
      // Tạo URI và đính kèm các query params tùy chọn
      final Map<String, String> queryParameters = {};
      if (category != null && category != "Tất cả") {
        queryParameters["category"] = category;
      }
      if (query != null && query.isNotEmpty) {
        queryParameters["q"] = query;
      }

      final baseUri = Uri.parse("${AppConfig.baseUrl}/api/fnb/food-items");
      final uri = baseUri.replace(queryParameters: queryParameters);

      final response = await http.get(uri, headers: headers);
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
        return data.map((json) => FoodItem.fromJson(json)).toList();
      }
    } catch (e) {
      print("Lỗi fetchFoodItems: $e");
    }
    return [];
  }

  // Lấy danh sách tất cả danh mục món ăn đang có trên DB để hiển thị bộ lọc (ánh xạ sang list string)
  Future<List<String>> fetchCategories() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/categories"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
        return data.map((e) => e["name"].toString()).toList();
      }
    } catch (e) {
      print("Lỗi fetchCategories: $e");
    }
    return [];
  }

  // Tạo món ăn mới
  Future<FoodItem?> createFoodItem(FoodItem item) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/food-items"),
        headers: headers,
        body: jsonEncode(item.toJson()),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        return FoodItem.fromJson(data);
      }
    } catch (e) {
      print("Lỗi createFoodItem: $e");
    }
    return null;
  }

  // Cập nhật thông tin món ăn (PUT)
  Future<FoodItem?> updateFoodItem(String itemId, Map<String, dynamic> updateData) async {
    try {
      final headers = await _getHeaders();
      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/food-items/$itemId"),
        headers: headers,
        body: jsonEncode(updateData),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        return FoodItem.fromJson(data);
      }
    } catch (e) {
      print("Lỗi updateFoodItem: $e");
    }
    return null;
  }

  // Cập nhật nhanh trạng thái bán hàng bằng PATCH
  Future<bool> toggleAvailability(String itemId, bool isAvailable) async {
    try {
      final headers = await _getHeaders();
      final response = await http.patch(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/food-items/$itemId/availability"),
        headers: headers,
        body: jsonEncode({"isAvailable": isAvailable}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi toggleAvailability: $e");
    }
    return false;
  }

  // Xoá món ăn khỏi thực đơn bằng DELETE
  Future<bool> deleteFoodItem(String itemId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/food-items/$itemId"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi deleteFoodItem: $e");
    }
    return false;
  }

  // Tạo danh mục món ăn mới
  Future<bool> createCategory(String name) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/categories"),
        headers: headers,
        body: jsonEncode({"name": name}),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print("Lỗi createCategory: $e");
    }
    return false;
  }

  // Lấy danh sách danh mục thô dạng Object [ { "id": "...", "name": "..." } ]
  Future<List<Map<String, dynamic>>> fetchCategoriesList() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/categories"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (e) {
      print("Lỗi fetchCategoriesList: $e");
    }
    return [];
  }

  // Thống kê số lượng món ăn trong từng danh mục
  Future<Map<String, int>> fetchCategoryCounts() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/categories/counts"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
        return data.map((key, value) => MapEntry(key, int.parse(value.toString())));
      }
    } catch (e) {
      print("Lỗi fetchCategoryCounts: $e");
    }
    return {};
  }

  // Cập nhật danh mục (đổi tên)
  Future<bool> updateCategory(String id, String name) async {
    try {
      final headers = await _getHeaders();
      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/categories/$id"),
        headers: headers,
        body: jsonEncode({"name": name}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi updateCategory: $e");
    }
    return false;
  }

  // Xóa danh mục
  Future<bool> deleteCategory(String id) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/categories/$id"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi deleteCategory: $e");
    }
    return false;
  }

  // Tạo đơn hàng F&B mới
  Future<Map<String, dynamic>?> createFnbOrder({
    required String tableNo,
    required List<Map<String, dynamic>> items,
    String customerId = "",
    String notes = "",
  }) async {
    try {
      final headers = await _getHeaders();
      final body = {
        "customerId": customerId,
        "tableNo": tableNo,
        "items": items,
        "notes": notes,
      };
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/orders"),
        headers: headers,
        body: jsonEncode(body),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (e) {
      print("Lỗi createFnbOrder: $e");
    }
    return null;
  }

  // Lấy chi tiết đơn hàng F&B
  Future<Map<String, dynamic>?> getFnbOrderDetails(String orderId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/orders/$orderId"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          return decoded;
        } else if (decoded is List && decoded.isNotEmpty) {
          final firstItem = decoded.first;
          if (firstItem is Map<String, dynamic>) {
            return firstItem;
          }
        }
      }
    } catch (e) {
      print("Lỗi getFnbOrderDetails: $e");
    }
    return null;
  }

  // Cập nhật trạng thái đơn hàng (Thanh toán / Hủy)
  Future<bool> updateFnbOrderStatus(String orderId, String status) async {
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
}
