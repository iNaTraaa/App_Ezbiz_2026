import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';

class UserController {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  // Cập nhật thông tin người dùng lên FastAPI
  Future<bool> updateUserInfo(UserModel user) async {
    try {
      print("--- [UserController] Bắt đầu lưu thông tin thanh toán ---");
      final headers = await _getHeaders();
      
      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/auth/profile"),
        headers: headers,
        body: jsonEncode(user.toJson()),
      );
      
      print("--- [UserController] Phản hồi cập nhật: ${response.statusCode} ---");
      return response.statusCode == 200;
    } catch (e) {
      print("Lỗi khi cập nhật thông tin lên FastAPI: $e");
      return false;
    }
  }

  // Lấy thông tin người dùng từ FastAPI
  Future<UserModel?> getUserInfo(String userId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/auth/profile"),
        headers: headers,
      );
      
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return UserModel.fromJson(data);
      }
      print("Lỗi khi lấy thông tin profile: Status ${response.statusCode}");
    } catch (e) {
      print("Lỗi khi lấy thông tin người dùng từ FastAPI: $e");
    }
    return null;
  }
}
