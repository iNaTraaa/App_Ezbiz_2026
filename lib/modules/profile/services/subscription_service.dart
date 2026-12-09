import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/profile/models/subscription_plan_model.dart';
import 'package:ezbiz/modules/profile/models/subscription_checkout_model.dart';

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

  // Lấy danh sách các gói subscription 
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
              .where((plan) => plan.isActive && !plan.isDeleted)
              .toList();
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

  // Kiểm tra trạng thái gói cước hiện tại của người dùng
  static Future<MySubscriptionStatusModel?> fetchMyStatus() async {
    try {
      final headers = await _getHeaders();
      final uri = Uri.parse("${AppConfig.baseUrl}/api/subscriptions/my-status");

      final response = await http.get(uri, headers: headers);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded['success'] == true && decoded['data'] != null) {
          return MySubscriptionStatusModel.fromJson(decoded['data']);
        }
      } else {
        print("Lỗi fetchMyStatus status: ${response.statusCode}");
      }
    } catch (e) {
      print("Lỗi fetchMyStatus: $e");
    }
    return null;
  }

  // Khởi tạo thanh toán mua / gia hạn gói (Checkout)
  static Future<CheckoutResponseModel?> createCheckout({
    required String planId,
    required int durationMonths,
  }) async {
    try {
      final headers = await _getHeaders();
      final uri = Uri.parse("${AppConfig.baseUrl}/api/subscriptions/checkout");

      final response = await http.post(
        uri,
        headers: headers,
        body: jsonEncode({
          "planId": planId,
          "durationMonths": durationMonths,
        }),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded['success'] == true && decoded['data'] != null) {
          return CheckoutResponseModel.fromJson(decoded['data']);
        }
      } else {
        print("Lỗi createCheckout status: ${response.statusCode}");
      }
    } catch (e) {
      print("Lỗi createCheckout: $e");
    }
    return null;
  }
}
