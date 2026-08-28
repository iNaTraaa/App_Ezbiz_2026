import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import '../models/predict_tax_model.dart';

class PredictTaxService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  // Lấy dữ liệu hiển thị số tiền thuế dự đoán 
  static Future<PredictTaxModel?> fetchPredictTax() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/predict-tax"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(utf8.decode(response.bodyBytes));
        if (body['status'] == 'success' && body['data'] != null) {
          return PredictTaxModel.fromJson(body['data']);
        }
      }
    } catch (e) {
      print("Lỗi fetchPredictTax: $e");
    }
    return null;
  }
}

