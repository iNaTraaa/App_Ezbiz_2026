import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ezbiz/config.dart';

class OtpService {
  // Sử dụng lại URL và Headers từ AppConfig
  static Future<bool> resendOtp(String email) async {
    try {
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/auth/send-otp"), 
        headers: AppConfig.headers,
        body: jsonEncode({"email": email}),
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> verifyOtp(String email, String otp) async {
    try {
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/auth/verify-otp"),
        headers: AppConfig.headers,
        body: jsonEncode({"email": email, "otp": otp}),
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
