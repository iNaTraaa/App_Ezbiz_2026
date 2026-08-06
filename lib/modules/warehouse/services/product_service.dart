import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class ProductService {
  // Lấy danh sách JWT Token từ bộ nhớ máy để làm header xác thực
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty)
        "Authorization": "Bearer $jwtToken"
    };
  }

  // Lấy danh sách tất cả sản phẩm
  static Future<List<Product>> getProducts(
      {String? category, String? provider}) async {
    try {
      final headers = await _getHeaders();
      String url = "${AppConfig.baseUrl}/api/products";

      List<String> queryParams = [];
      if (category != null && category.isNotEmpty) {
        queryParams.add("category=${Uri.encodeComponent(category)}");
      }
      if (provider != null && provider.isNotEmpty) {
        queryParams.add("provider=${Uri.encodeComponent(provider)}");
      }
      if (queryParams.isNotEmpty) {
        url += "?${queryParams.join('&')}";
      }

      final response = await http.get(Uri.parse(url), headers: headers);
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .map((json) => Product.fromMap(json, json['id'] ?? ''))
            .toList();
      }
    } catch (e) {
      print("Lỗi lấy danh sách sản phẩm: $e");
    }
    return [];
  }

  // Lấy danh sách tất cả danh mục sản phẩm của shop
  static Future<List<String>> getProductCategories() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/products/categories"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((item) => item.toString()).toList();
      }
    } catch (e) {
      print("Lỗi lấy danh sách phân loại sản phẩm: $e");
    }
    return [];
  }

  // Lấy sản phẩm dựa theo mã SKU từ FastAPI
  static Future<Product?> getProductBySKU(String sku) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse(
            "${AppConfig.baseUrl}/api/products/sku/${Uri.encodeComponent(sku.trim())}"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return Product.fromMap(data, data['id'] ?? '');
      }
    } catch (e) {
      print("Lỗi tìm sản phẩm theo SKU: $e");
    }
    return null;
  }

  // Kiểm tra mã SKU có trùng lặp không
  static Future<bool> checkSkuUnique(String sku, {String? excludeId}) async {
    try {
      final headers = await _getHeaders();
      String url =
          "${AppConfig.baseUrl}/api/products/sku-check?sku=${Uri.encodeComponent(sku.trim())}";
      if (excludeId != null && excludeId.isNotEmpty) {
        url += "&exclude_id=${Uri.encodeComponent(excludeId)}";
      }

      final response = await http.get(Uri.parse(url), headers: headers);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['is_unique'] ?? false;
      }
    } catch (e) {
      print("Lỗi kiểm tra SKU độc nhất: $e");
    }
    return false;
  }

  // Thêm mới sản phẩm vào cơ sở dữ liệu qua FastAPI
  static Future<bool> addProduct(Product product) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/products"),
        headers: headers,
        body: jsonEncode(product.toMap()),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi thêm sản phẩm mới: $e");
      return false;
    }
  }

  // Cập nhật thông tin sản phẩm có sẵn
  static Future<bool> updateProduct(Product product) async {
    try {
      final headers = await _getHeaders();
      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/products/${product.id}"),
        headers: headers,
        body: jsonEncode(product.toMap()),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi cập nhật sản phẩm: $e");
      return false;
    }
  }

  // Xóa sản phẩm khỏi hệ thống
  static Future<bool> deleteProduct(String productId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/products/$productId"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi xóa sản phẩm: $e");
      return false;
    }
  }

  // Nhập thêm số lượng hàng tồn kho cho sản phẩm có sẵn
  static Future<bool> restockProduct(
      String productId, int addedQuantity) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/products/restock"),
        headers: headers,
        body: jsonEncode(
            {"productId": productId, "addedQuantity": addedQuantity}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi nhập thêm số lượng kho: $e");
      return false;
    }
  }

  // Trừ kho hàng loạt cho nhiều sản phẩm trong đơn hàng
  static Future<bool> decreaseStock(List<CartItem> cartItems) async {
    try {
      final headers = await _getHeaders();
      final bodyData = {
        "items": cartItems
            .map((item) =>
                {"productId": item.product.id, "quantity": item.quantity})
            .toList()
      };

      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/products/decrease-stock"),
        headers: headers,
        body: jsonEncode(bodyData),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi trừ kho sản phẩm: $e");
      return false;
    }
  }

  // Hoàn lại kho hàng loạt cho nhiều sản phẩm khi hủy đơn
  static Future<bool> increaseStock(List<CartItem> cartItems) async {
    try {
      final headers = await _getHeaders();
      final bodyData = {
        "items": cartItems
            .map((item) =>
                {"productId": item.product.id, "quantity": item.quantity})
            .toList()
      };

      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/products/increase-stock"),
        headers: headers,
        body: jsonEncode(bodyData),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi hoàn kho sản phẩm: $e");
      return false;
    }
  }

  // Lấy chi tiết sản phẩm theo ID 
  static Future<Product?> getProductById(String id) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/products/$id"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return Product.fromMap(data, data['id'] ?? '');
      }
    } catch (e) {
      print("Lỗi lấy chi tiết sản phẩm: $e");
    }
    return null;
  }
}
