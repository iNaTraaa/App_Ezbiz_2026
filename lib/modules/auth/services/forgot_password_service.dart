import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ezbiz/core/constants/app_config.dart';

class ForgotPasswordService {
  //  Gửi OTP đặt lại mật khẩu qua email
  static Future<(bool, String)> sendOtp(String email) async {
    return _post('/auth/forgot-password/send-otp', {
      'email': email.trim().toLowerCase(),
    });
  }

  // Xác thực mã OTP
  static Future<(bool, String)> verifyOtp(String email, String otp) async {
    return _post('/auth/forgot-password/verify-otp', {
      'email': email.trim().toLowerCase(),
      'otp': otp,
    });
  }

  // Đặt lại mật khẩu mới 
  static Future<(bool, String)> resetPassword(
      String email, String newPassword) async {
    return _post('/auth/forgot-password/reset', {
      'email': email.trim().toLowerCase(),
      'newPassword': newPassword,
    });
  }

  // Helper gọi POST, trả về (isSuccess, message từ server)
  static Future<(bool, String)> _post(
      String path, Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.baseUrl}$path'),
        headers: AppConfig.headers,
        body: jsonEncode(body),
      );

      final decoded =
          response.body.isNotEmpty ? jsonDecode(response.body) : {};

      if (response.statusCode == 200) {
        return (true, decoded['message']?.toString() ?? 'Thành công!');
      }

      // Lỗi 
      final detail = decoded is Map ? decoded['detail'] : null;
      String message;
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        message = (first is Map && first['msg'] != null)
            ? first['msg'].toString()
            : 'Dữ liệu không hợp lệ!';
      } else {
        message = detail?.toString() ?? 'Yêu cầu thất bại!';
      }
      return (false, message);
    } catch (e) {
      return (false, 'Lỗi kết nối server!');
    }
  }
}
