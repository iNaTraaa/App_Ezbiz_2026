import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/auth/services/auth_service.dart';
import 'package:ezbiz/modules/auth/views/login.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthController extends GetxController {
  final AuthService _authService = AuthService();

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

  // Kiểm tra trạng thái đăng nhập qua Token lưu trong máy
  Future<void> checkLoginStatus() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      isGoogleLogin.value = prefs.getBool('is_google_login') ?? false;

      final profile = await _authService.getProfile();
      if (profile != null) {
        currentUser.value = profile;
      } else {
        currentUser.value = null;
      }
    } catch (e) {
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
        await checkLoginStatus();
        Get.offAll(() => const MainPage());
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
        await checkLoginStatus();
        Get.offAll(() => const MainPage());
      } else {
        Get.snackbar("Lỗi", result, snackPosition: SnackPosition.TOP);
      }
    } finally {
      isLoading.value = false;
    }
  }

  // Xử lý đăng xuất
  Future<void> logout() async {
    await _authService.signOut();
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
      return false;
    } finally {
      isLoading.value = false;
    }
  }
}
