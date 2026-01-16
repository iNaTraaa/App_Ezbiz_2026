import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ezbiz/config.dart';

class OtpService {
  static Future<bool> resendOtp(String email) async {
    try {
      final response = await http.post(
          Uri.parse("${AppConfig.baseUrl}/auth/send-otp"),
          headers: AppConfig.headers,
          body: jsonEncode({"email": email}));

      if (response.statusCode == 200) {
        print("OTP Sent Successfully");
        return true;
      } else {
        // In ra lỗi để debug (ví dụ: lỗi 429 - spam)
        print("Failed to send OTP: ${response.body}");
        return false;
      }
    } catch (e) {
      print("Error connecting to server: $e");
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
      print("Error verifying OTP: $e");
      return false;
    }
  }
}
