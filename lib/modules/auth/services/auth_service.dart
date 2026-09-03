import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class AuthService {
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: AppConfig.googleServerClientId,
    scopes: ['email', 'profile'],
  );

  // Đăng ký tài khoản mới bằng email và mật khẩu qua Backend FastAPI
  Future<String> register(UserModel user, String password) async {
    if (password.length < 6) {
      return "Mật khẩu phải có ít nhất 6 ký tự!";
    }

    try {
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/auth/register"),
        headers: AppConfig.headers,
        body: jsonEncode({
          "fullName": user.fullName,
          "email": user.email,
          "password": password,
          "mst": user.mst,
          "activeBusinessType": user.businessType ?? 'grocery',
        }),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return "Đăng ký thành công!";
      } else {
        return data['detail'] ?? "Đăng ký không thành công.";
      }
    } catch (e) {
      return "Lỗi kết nối tới máy chủ: ${e.toString()}";
    }
  }

  // Kiểm tra email đã tồn tại 
  Future<bool> checkEmailExists(String email) async {
    try {
      final response = await http.get(
        Uri.parse(
          "${AppConfig.baseUrl}/api/auth/check-email?email=${Uri.encodeComponent(email.trim())}",
        ),
        headers: AppConfig.headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['exists'] ?? false;
      }
      return false;
    } catch (e) {
      print("Lỗi kiểm tra email: $e");
      return false;
    }
  }

  // Đăng nhập bằng Google
  Future<bool> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return false;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null) {
        return false;
      }

      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/auth/google"),
        headers: AppConfig.headers,
        body: jsonEncode({"idToken": idToken}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final String jwtToken = data['token'];
        final String userId = data['user']['id'];

        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_token', jwtToken);
        await prefs.setString('user_id', userId);
        await prefs.setBool('is_logged_in', true);
        await prefs.setBool('is_google_login', true);
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Đăng nhập bằng email và mật khẩu
  Future<String> login(String email, String password) async {
    try {
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/auth/login"),
        headers: AppConfig.headers,
        body: jsonEncode({"email": email.trim(), "password": password.trim()}),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final String jwtToken = data['token'];
        final String userId = data['user']['id'];

        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_token', jwtToken);
        await prefs.setString('user_id', userId);
        await prefs.setBool('is_logged_in', true);
        await prefs.setBool('is_google_login', false);

        return "success";
      } else {
        return data['detail'] ?? "Đăng nhập thất bại.";
      }
    } catch (e) {
      return "Lỗi kết nối mạng. Vui lòng kiểm tra internet.";
    }
  }

  // Lấy thông tin profile của người dùng hiện tại
  Future<UserModel?> getProfile() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? jwtToken = prefs.getString('user_token');

      if (jwtToken == null || jwtToken.isEmpty) {
        return null;
      }

      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/auth/profile"),
        headers: {...AppConfig.headers, "Authorization": "Bearer $jwtToken"},
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return UserModel.fromJson(data);
      }
    } catch (e) {
      print("Lỗi GetProfile: $e");
    }
    return null;
  }

  // Chuyển mô hình kinh doanh sang FnB hoặc Grocery/Tạp hóa
  Future<bool> switchBusinessType(String type) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? jwtToken = prefs.getString('user_token');

      if (jwtToken == null || jwtToken.isEmpty) {
        return false;
      }

      final headers = {
        ...AppConfig.headers,
        "Authorization": "Bearer $jwtToken",
      };

      final String modelValue = type.toLowerCase() == 'fnb' ? 'fnb' : 'grocery';

      final response = await http.put(
        Uri.parse("${AppConfig.baseUrl}/api/auth/business-type"),
        headers: headers,
        body: jsonEncode({
          "activeBusinessType": modelValue,
        }),
      );

      return response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204;
    } catch (e) {
      print("Lỗi chuyển mô hình kinh doanh: $e");
      return false;
    }
  }

  // Chuyển mô hình kinh doanh từ Tạp hóa sang FnB
  Future<bool> switchBusinessTypeToFnb() async {
    return switchBusinessType('FnB');
  }

  // Đăng xuất xóa session lưu trữ
  Future<void> signOut() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_token');
      await prefs.remove('user_id');
      await prefs.remove('is_google_login');
      await prefs.setBool('is_logged_in', false);

      await _googleSignIn.signOut();
    } catch (e) {
      print("Lỗi khi đăng xuất: $e");
    }
  }
}
