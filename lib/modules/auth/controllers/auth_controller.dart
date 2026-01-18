import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:ezbiz/models/user_model.dart';
import 'package:ezbiz/modules/auth/services/auth_service.dart';
import 'package:ezbiz/modules/auth/views/login.dart';

class AuthController extends GetxController {
  final AuthService _authService = AuthService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  var isLoading = false.obs;
  var currentUser = Rxn<UserModel>();

  // Lắng nghe User của Firebase (dùng để điều hướng)
  late Rx<User?> _firebaseUser;

  @override
  void onInit() {
    super.onInit();
    _firebaseUser = Rx<User?>(_auth.currentUser);
    _firebaseUser.bindStream(_auth.authStateChanges());
    ever(_firebaseUser, _initialScreen);
  }

  // Hàm điều hướng ban đầu và xử lý Profile
  Future<void> _initialScreen(User? user) async {
    if (user == null) {
      print(" Người dùng chưa đăng nhập.");
      currentUser.value = null;
    } else {
      print(" Đang lấy dữ liệu cho: ${user.email}");
      // Tự động cập nhật Profile khi User tồn tại
      currentUser.value = await _authService.getProfile();
    }
  }

  // Xử lý Đăng ký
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

  Future<void> handleGoogleSignIn() async {
    try {
      isLoading.value = true;
      UserCredential? result = await _authService.signInWithGoogle();

      if (result != null) {
        // Đăng nhập thành công, điều hướng về Home
        Get.offAll(() => const MainPage());
      } else {
        // User hủy hoặc có lỗi (nhưng không crash)
        print("Đăng nhập Google bị hủy hoặc không thành công");
      }
    } catch (e) {
      Get.snackbar("Lỗi", "Đăng nhập Google thất bại: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // Xử lý Đăng nhập
  Future<void> handleLogin(String email, String password) async {
    try {
      isLoading.value = true;
      String? result = await _authService.login(email, password);

      if (result == "success") {
        // Sau khi login, ever() sẽ kích hoạt _initialScreen để lấy profile
        Get.offAll(() => const MainPage());
      } else {
        Get.snackbar("Lỗi", "Email hoặc mật khẩu không đúng",
            snackPosition: SnackPosition.BOTTOM);
      }
    } finally {
      isLoading.value = false;
    }
  }

  // Đăng xuất
  Future<void> logout() async {
    await _authService.signOut();
    currentUser.value = null;
    Get.offAll(() => const LoginPage());
  }
}
