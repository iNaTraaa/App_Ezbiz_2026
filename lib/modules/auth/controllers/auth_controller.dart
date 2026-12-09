import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/auth/services/auth_service.dart';
import 'package:ezbiz/modules/auth/views/login.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthController extends GetxController {
  final AuthService _authService = AuthService();

  // Key lưu bộ nhớ đệm thông tin người dùng cục bộ
  static const String _userCacheKey = 'cached_user_profile';

  // Biến theo dõi trạng thái đang tải
  var isLoading = false.obs;

  // Thông tin người dùng hiện tại (null nếu chưa đăng nhập)
  var currentUser = Rxn<UserModel>();

  // Biến xác định đăng nhập bằng Google hay bằng Email/Password
  var isGoogleLogin = false.obs;

  // Hàm này chạy khi controller được khởi tạo
  @override
  void onInit() {
    super.onInit();
    checkLoginStatus();
  }

  bool _isShowingLockedDialog = false;

  // Hiển thị dialog thông báo tài khoản bị khóa
  void showAccountLockedDialog({String? message}) {
    if (_isShowingLockedDialog) return;
    _isShowingLockedDialog = true;

    // Ngay lập tức xóa token và phiên làm việc trong máy
    _clearSession();

    final displayMessage = (message != null && message.trim().isNotEmpty)
        ? message
        : "Tài khoản của bạn đã bị khóa";

    Get.closeAllSnackbars();

    Get.dialog(
      PopScope(
        canPop: false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          title: Row(
            children: const [
              Icon(Icons.lock_person_rounded,
                  color: Colors.redAccent, size: 28),
              SizedBox(width: 10),
              Text(
                "Thông báo",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          content: Text(
            displayMessage,
            style: const TextStyle(fontSize: 15, color: Colors.black87),
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                onPressed: () async {
                  _isShowingLockedDialog = false;
                  await logout();
                },
                child: const Text(
                  "Đăng xuất",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      barrierDismissible: false,
    );
  }

  // Xóa phiên đăng nhập cục bộ
  Future<void> _clearSession() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_token');
      await prefs.remove('user_id');
      await prefs.remove('is_google_login');
      await prefs.setBool('is_logged_in', false);
      await prefs.remove(_userCacheKey);
      currentUser.value = null;
    } catch (e) {
      print("Lỗi _clearSession: $e");
    }
  }

  // Kiểm tra trạng thái đăng nhập qua Token lưu trong máy và đọc/ghi cache
  // Trả về true nếu tài khoản đang hoạt động, false nếu bị khóa hoặc chưa đăng nhập
  Future<bool> checkLoginStatus() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      isGoogleLogin.value = prefs.getBool('is_google_login') ?? false;

      // Đọc ngay dữ liệu từ bộ nhớ đệm SharedPreferences để hiển thị tức thì (kể cả offline)
      _loadCachedProfile(prefs);
      if (currentUser.value != null && currentUser.value!.isActive == false) {
        showAccountLockedDialog();
        return false;
      }

      // Cập nhật thông tin mới nhất từ máy chủ nếu có kết nối mạng
      final profile = await _authService.getProfile();
      if (profile != null) {
        currentUser.value = profile;
        await prefs.setString(_userCacheKey, jsonEncode(profile.toJson()));

        // Kiểm tra nếu tài khoản bị khóa (khác isActive)
        if (profile.isActive == false) {
          showAccountLockedDialog();
          return false;
        }
      }
      return true;
    } catch (e) {
      print("Không thể tải profile online (có thể do mất mạng): $e");
      return true;
    }
  }

  // Khôi phục profile từ shared preferences
  void _loadCachedProfile(SharedPreferences prefs) {
    String? cachedJson = prefs.getString(_userCacheKey);
    if (cachedJson != null && cachedJson.isNotEmpty) {
      try {
        final Map<String, dynamic> userMap = jsonDecode(cachedJson);
        currentUser.value = UserModel.fromJson(userMap);
      } catch (e) {
        print("Lỗi load cached user profile: $e");
        currentUser.value = null;
      }
    } else {
      currentUser.value = null;
    }
  }

  // Xử lý đăng ký tài khoản mới
  Future<void> handleRegister(UserModel user, String password) async {
    try {
      isLoading.value = true;
      String result = await _authService.register(user, password);

      if (result == "Đăng ký thành công!") {
        Get.snackbar("Thành công", "Chào mừng hộ kinh doanh mới!");
      } else {
        Get.snackbar("Thất bại", result);
      }
    } finally {
      isLoading.value = false;
    }
  }

  // Xử lý đăng nhập bằng Google
  Future<void> handleGoogleSignIn() async {
    try {
      isLoading.value = true;
      bool success = await _authService.signInWithGoogle();

      if (success) {
        final isValid = await checkLoginStatus();
        if (isValid) {
          Get.offAll(() => const MainPage());
        }
      } else {
        print("Đăng nhập Google bị hủy hoặc không thành công");
      }
    } catch (e) {
      Get.snackbar("Lỗi", "Đăng nhập Google thất bại: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // Xử lý đăng nhập bằng email và mật khẩu
  Future<void> handleLogin(String email, String password) async {
    try {
      isLoading.value = true;
      String result = await _authService.login(email, password);

      if (result == "success") {
        final isValid = await checkLoginStatus();
        if (isValid) {
          Get.offAll(() => const MainPage());
        }
      } else {
        Get.snackbar("Lỗi", result, snackPosition: SnackPosition.TOP);
      }
    } finally {
      isLoading.value = false;
    }
  }

  // Xử lý đăng xuất (Xóa cả cache profile)
  Future<void> logout() async {
    FocusManager.instance.primaryFocus?.unfocus();
    Get.closeAllSnackbars();
    if (Get.isDialogOpen ?? false) {
      Get.back();
    }
    if (Get.isBottomSheetOpen ?? false) {
      Get.back();
    }
    await _authService.signOut();
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userCacheKey);
    currentUser.value = null;
    Get.offAll(() => const LoginPage());
  }

  // Thay đổi mô hình kinh doanh
  Future<bool> changeBusinessType(String type) async {
    try {
      isLoading.value = true;
      bool success = await _authService.switchBusinessType(type);
      if (success) {
        await checkLoginStatus();
        return true;
      }
      return false;
    } catch (e) {
      print("Lỗi khi đổi mô hình kinh doanh: $e");
      if (currentUser.value != null) {
        currentUser.value!.businessType = type;
        currentUser.refresh();
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(
            _userCacheKey, jsonEncode(currentUser.value!.toJson()));
      }
      return false;
    } finally {
      isLoading.value = false;
    }
  }
}
