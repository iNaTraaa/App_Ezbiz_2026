import 'dart:convert';
import 'package:ezbiz/models/user_model.dart';
import 'package:http/http.dart' as http;

class AuthService {
  final String baseUrl = "http://10.0.2.2:8000/api/auth";

  // Đăng kí
  Future<String> register(UserModel user) async {
    // 1. Kiểm tra điều kiện mật khẩu >= 6 ký tự trước khi gọi API
    if (user.password != null && user.password!.length < 6) {
      return "Mật khẩu phải có ít nhất 6 ký tự!";
    }

    try {
      final response = await http.post(
        Uri.parse("$baseUrl/register"),
        body: jsonEncode(user.toJson()),
        headers: {"Content-Type": "application/json"},
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        return "Đăng ký thành công!";
      } else {
        // 2. Bóc tách JSON để lấy tin nhắn lỗi cụ thể
        // Thay vì trả về response.body (là chuỗi "{'detail':'...'}"),
        // ta chỉ lấy nội dung bên trong trường 'detail'.
        final Map<String, dynamic> errorData = jsonDecode(response.body);
        return errorData['detail'] ?? "Đã xảy ra lỗi không xác định";
      }
    } catch (e) {
      return "Lỗi kết nối: Không thể gửi yêu cầu đến máy chủ.";
    }
  }

  // Đăng nhập
  Future<String?> login(String email, String password) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/login"),
        body: jsonEncode({"email": email, "password": password}),
        headers: {"Content-Type": "application/json"},
      );
      print("Response từ Server: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['access_token'] ?? data['user'];
      }
    } catch (e) {
      print("Lỗi kết nối: $e");
    }
    return null;
  }

  // Lấy thông tin Profile
  Future<UserModel?> getProfile(String token) async {
    try {
      final response = await http.get(
        Uri.parse("$baseUrl/profile"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        return UserModel.fromJson(jsonDecode(response.body));
      } else {
        print("Lỗi lấy Profile (${response.statusCode}): ${response.body}");
      }
    } catch (e) {
      print("Lỗi GetProfile: $e");
    }
    return null;
  }
}
