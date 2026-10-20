import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/profile/models/subscription_plan_model.dart';

class SubscriptionService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty)
        "Authorization": "Bearer $jwtToken"
    };
  }

  // Lấy danh sách các gói dịch vụ từ API
  static Future<List<SubscriptionPlanModel>> fetchPlans() async {
    try {
      final headers = await _getHeaders();
      final uri = Uri.parse("${AppConfig.baseUrl}/api/subscriptions/plans");

      final response = await http.get(uri, headers: headers);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded['success'] == true && decoded['data'] is List) {
          final list = (decoded['data'] as List)
              .map((item) => SubscriptionPlanModel.fromJson(item))
              .toList();
          // Sắp xếp theo thứ tự `order`
          list.sort((a, b) => a.order.compareTo(b.order));
          return list;
        }
      } else {
        print("Lỗi fetchPlans status: ${response.statusCode}");
      }
    } catch (e) {
      print("Lỗi fetchPlans: $e");
    }
    return [];
  }
}

