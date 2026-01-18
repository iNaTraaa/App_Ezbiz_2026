import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/auth/services/auth_service.dart';
import 'package:ezbiz/modules/auth/views/login.dart';

// Lớp này dùng để quản lý xác thực người dùng (đăng nhập, đăng ký, đăng xuất)
// Sử dụng GetX để quản lý trạng thái và điều hướng
class AuthController extends GetxController {
  // Dịch vụ xác thực để gọi các hàm Firebase
  final AuthService _authService = AuthService();

  // Đối tượng Firebase Auth để kiểm tra trạng thái đăng nhập
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Biến theo dõi trạng thái đang tải
  var isLoading = false.obs;

  // Thông tin người dùng hiện tại (null nếu chưa đăng nhập)
  var currentUser = Rxn<UserModel>();

  // Biến lắng nghe trạng thái đăng nhập của Firebase
  late Rx<User?> _firebaseUser;

  // Hàm này chạy khi controller được khởi tạo
  // Bắt đầu lắng nghe sự thay đổi trạng thái đăng nhập
  @override
  void onInit() {
    super.onInit();
    _firebaseUser = Rx<User?>(_auth.currentUser);
    _firebaseUser.bindStream(_auth.authStateChanges());
    ever(_firebaseUser, _initialScreen);
  }

  // Hàm xử lý khi trạng thái đăng nhập thay đổi
  // Nếu có user thì lấy thông tin profile, nếu không thì xóa currentUser
  Future<void> _initialScreen(User? user) async {
    if (user == null) {
      print(" Người dùng chưa đăng nhập.");
      currentUser.value = null;
    } else {
      print(" Đang lấy dữ liệu cho: ${user.email}");
      // Tự động lấy thông tin profile khi đăng nhập thành công
      currentUser.value = await _authService.getProfile();
    }
  }

  // Xử lý đăng ký tài khoản mới
  // Nhận vào thông tin user và mật khẩu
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
  // Nếu thành công thì chuyển tới trang chính
  Future<void> handleGoogleSignIn() async {
    try {
      isLoading.value = true;
      UserCredential? result = await _authService.signInWithGoogle();

      if (result != null) {
        // Đăng nhập thành công, chuyển về trang chính
        Get.offAll(() => const MainPage());
      } else {
        // Người dùng hủy hoặc có lỗi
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
      String? result = await _authService.login(email, password);

      if (result == "success") {
        // Đăng nhập thành công, chuyển về trang chính
        Get.offAll(() => const MainPage());
      } else {
        Get.snackbar("Lỗi", "Email hoặc mật khẩu không đúng",
            snackPosition: SnackPosition.BOTTOM);
      }
    } finally {
      isLoading.value = false;
    }
  }

  // Xử lý đăng xuất
  // Xóa thông tin user và quay về trang đăng nhập
  Future<void> logout() async {
    await _authService.signOut();
    currentUser.value = null;
    Get.offAll(() => const LoginPage());
  }
}
