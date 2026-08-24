import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import '../models/fnb_performance_model.dart';
import '../models/fnb_chart_model.dart';

class FnbAnalysisService {
  Future<Map<String, String>> _getHeaders() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken",
    };
  }

  // 1. Lấy dữ liệu Hiệu suất F&B
  Future<FnbPerformanceModel?> fetchPerformance() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/analysis/performance"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        return FnbPerformanceModel.fromJson(jsonDecode(utf8.decode(response.bodyBytes)));
      }
    } catch (e) {
      print("Lỗi fetchPerformance F&B: $e");
    }
    return null;
  }

  // 2. Lấy dữ liệu Biểu đồ F&B
  Future<FnbChartsModel?> fetchCharts() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/analysis/charts"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        return FnbChartsModel.fromJson(jsonDecode(utf8.decode(response.bodyBytes)));
      }
    } catch (e) {
      print("Lỗi fetchCharts F&B: $e");
    }
    return null;
  }

  // 3. Kích hoạt đồng bộ hóa dữ liệu thủ công
  Future<bool> triggerSync() async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/fnb/analysis/sync"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi triggerSync F&B: $e");
    }
    return false;
  }
}
