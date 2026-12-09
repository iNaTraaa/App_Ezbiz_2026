import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/analysis/models/product_compare_price_model.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class AnalysisService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  static const String _performanceCacheKey = 'cached_shop_performance';

  // Lưu cache dữ liệu hiệu suất cửa hàng
  static Future<void> saveShopPerformanceCache(Map<String, dynamic> data) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_performanceCacheKey, jsonEncode(data));
    } catch (e) {
      print("Lỗi lưu cache hiệu suất cửa hàng: $e");
    }
  }

  // Lọc cache dữ liệu hiệu suất cửa hàng
  static Future<Map<String, dynamic>?> getShopPerformanceCache() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      final cachedStr = prefs.getString(_performanceCacheKey);
      if (cachedStr != null && cachedStr.isNotEmpty) {
        return jsonDecode(cachedStr) as Map<String, dynamic>;
      }
    } catch (e) {
      print("Lỗi đọc cache hiệu suất cửa hàng: $e");
    }
    return null;
  }

  // Lấy dữ liệu hiệu suất cửa hàng
  static Future<Map<String, dynamic>?> getShopPerformance() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/analysis/shop-performance"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (e) {
      print("Lỗi lấy hiệu suất cửa hàng: $e");
    }
    return null;
  }

  // Lấy danh sách so sánh giá sản phẩm
  static Future<List<ProductComparePriceModel>> getComparePrices() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/analysis/compare-prices"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => ProductComparePriceModel.fromMap(json, json['id'] ?? '')).toList();
      }
    } catch (e) {
      print("Lỗi lấy danh sách so sánh giá: $e");
    }
    return [];
  }

  static DateTime _parseLabelToDateTime(String label, String filter) {
    final now = DateTime.now();
    try {
      if (filter == "Hôm nay") {
        final parts = label.split(":");
        final hour = int.parse(parts[0]);
        return DateTime(now.year, now.month, now.day, hour);
      } else if (filter == "7 ngày" || filter == "30 ngày") {
        final parts = label.split("/");
        final day = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        return DateTime(now.year, month, day);
      } else if (filter == "Năm nay") {
        final cleaned = label.replaceAll("Tháng", "").trim();
        final month = int.parse(cleaned);
        return DateTime(now.year, month, 15);
      }
    } catch (e) {
      print("Lỗi parse nhãn thời gian: $e");
    }
    return now;
  }

  // Lấy dữ liệu biểu đồ doanh thu
  static Future<List<OrderModel>> getRevenueChart(String filter) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/analysis/revenue-chart?filter=${Uri.encodeComponent(filter)}"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((item) {
          final label = item['label'] as String;
          final value = (item['value'] as num).toDouble();
          return OrderModel(
            id: '',
            orderCode: '',
            customerId: '',
            totalAmount: value,
            status: 'completed',
            isPrinted: false,
            createdAt: _parseLabelToDateTime(label, filter),
            items: [],
          );
        }).toList();
      }
    } catch (e) {
      print("Lỗi lấy biểu đồ doanh thu: $e");
    }
    return [];
  }

  // Lấy dữ liệu biểu đồ nhập xuất kho
  static Future<List<InventoryTransaction>> getInventoryChart(String filter) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/analysis/inventory-chart?filter=${Uri.encodeComponent(filter)}"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<InventoryTransaction> transactions = [];
        
        if (data['import'] != null) {
          for (var item in data['import']) {
            final label = item['label'] as String;
            final value = (item['value'] as num).toDouble();
            transactions.add(InventoryTransaction(
              id: '',
              productId: '',
              productName: '',
              quantity: 0,
              priceAtTime: 0,
              totalValue: value,
              type: 'import',
              timestamp: _parseLabelToDateTime(label, filter),
              note: '',
              stockAfter: 0,
            ));
          }
        }
        
        if (data['export'] != null) {
          for (var item in data['export']) {
            final label = item['label'] as String;
            final value = (item['value'] as num).toDouble();
            transactions.add(InventoryTransaction(
              id: '',
              productId: '',
              productName: '',
              quantity: 0,
              priceAtTime: 0,
              totalValue: value,
              type: 'export',
              timestamp: _parseLabelToDateTime(label, filter),
              note: '',
              stockAfter: 0,
            ));
          }
        }
        return transactions;
      }
    } catch (e) {
      print("Lỗi lấy biểu đồ nhập xuất kho: $e");
    }
    return [];
  }

  // Lấy dữ liệu bảng xếp hạng sản phẩm bán chạy
  static Future<List<OrderModel>> getProductRanking(String filter) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/analysis/product-ranking?filter=${Uri.encodeComponent(filter)}"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((item) {
          final pId = item['productId'] as String;
          final pName = item['productName'] as String;
          final qty = item['totalQty'] as int;
          final revenue = (item['totalRevenue'] as num).toDouble();
          
          return OrderModel(
            id: '',
            orderCode: '',
            customerId: '',
            totalAmount: revenue,
            status: 'completed',
            isPrinted: false,
            createdAt: DateTime.now(),
            items: [
              OrderItem(
                productId: pId,
                productName: pName,
                quantity: qty,
                price: qty > 0 ? (revenue / qty) : revenue,
              )
            ],
          );
        }).toList();
      }
    } catch (e) {
      print("Lỗi lấy bảng xếp hạng sản phẩm: $e");
    }
    return [];
  }

  // Lấy toàn bộ dữ liệu biểu đồ phân tích (revenue, inventory, ranking của cả 4 filter)
  static Future<Map<String, dynamic>?> getShopCharts() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/analysis/shop-charts"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (e) {
      print("Lỗi lấy toàn bộ biểu đồ phân tích: $e");
    }
    return null;
  }
}
