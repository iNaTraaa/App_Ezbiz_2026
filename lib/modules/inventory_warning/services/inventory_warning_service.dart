import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';

class InventoryWarningService {
  Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  // Lấy danh sách sản phẩm tồn kho thấp (≤ 20)
  Future<List<Product>> getLowStockProducts() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/products/low-stock"),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return list.map((item) {
          final id = item['id'] as String;
          return Product.fromMap(item, id);
        }).toList();
      }
    } catch (e) {
      print("Lỗi lấy sản phẩm tồn kho thấp: $e");
    }
    return [];
  }

  // Lấy danh sách sản phẩm bán chậm
  Future<List<Map<String, dynamic>>> getSlowMovingProducts() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/products/slow-moving"),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return list.map((item) {
          final pMap = item['product'] as Map<String, dynamic>?;
          Product? product;
          if (pMap != null) {
            final id = pMap['id'] as String;
            product = Product.fromMap(pMap, id);
          }
          return {
            'product': product,
            'name': item['name'] ?? '',
            'sales': item['sales'] ?? 0,
            'sku': item['sku'] ?? 'N/A',
            'imageUrl': item['imageUrl'],
          };
        }).toList();
      }
    } catch (e) {
      print("Lỗi lấy sản phẩm bán chậm: $e");
    }
    return [];
  }
}
