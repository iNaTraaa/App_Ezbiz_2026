import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ezbiz/core/constants/app_config.dart';

// Lớp này dùng để gửi và xác thực mã OTP qua email
// Sử dụng API backend để gửi và kiểm tra OTP
class OtpService {
  // Gửi mã OTP đến email người dùng
  // Trả về true nếu gửi thành công, false nếu thất bại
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
        print("Failed to send OTP: ${response.body}");
        return false;
      }
    } catch (e) {
      print("Error connecting to server: $e");
      return false;
    }
  }

  // Xác thực mã OTP người dùng nhập vào
  // Trả về true nếu OTP đúng, false nếu sai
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
