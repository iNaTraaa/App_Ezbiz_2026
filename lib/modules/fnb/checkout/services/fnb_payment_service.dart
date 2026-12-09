import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class FnbPaymentService {
  Future<Map<String, String>> _getHeaders() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken",
    };
  }

  // 1. Lấy link ảnh QR code VietQR
  Future<String?> generateQrLink(String orderId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/generate-qr/$orderId"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['status'] == 'success') {
          return data['qr_url'];
        }
      }
    } catch (e) {
      print("Lỗi generateQrLink: $e");
    }
    return null;
  }

  // 2. Xác nhận thanh toán thủ công (Tiền mặt / Khác)
  Future<bool> confirmPaymentManual(String orderCode, String sellerId) async {
    try {
      final headers = await _getHeaders();
      final body = {
        "order_code": orderCode,
        "seller_id": sellerId,
      };
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/confirm-payment"),
        headers: headers,
        body: jsonEncode(body),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi confirmPaymentManual: $e");
    }
    return false;
  }
}
