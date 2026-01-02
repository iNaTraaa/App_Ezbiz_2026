import 'package:flutter/material.dart';
import 'package:ezbiz/models/user_model.dart';
import 'package:ezbiz/modules/auth/services/auth_service.dart';
import 'package:get/get.dart';
// StateManager dùng GetX

class AuthController extends GetxController {
  var isLoading = false.obs;
  var currentUser = Rxn<UserModel>();
  final AuthService _authService = AuthService();

  // Xử lí đăng kí
  Future<void> handleRegister(
    String name,
    String email,
    String mst,
    String password,
  ) async {
    isLoading.value = true;
    UserModel newUser = UserModel(
      fullName: name,
      email: email,
      mst: mst,
      password: password,
    );
    String? result = await _authService.register(newUser);
    isLoading.value = false;
    if (result == 'Đăng kí thành công') {
      Get.back(); // Quay lại trang login
      Get.snackbar("Thành công", result, snackPosition: SnackPosition.BOTTOM);
    } else {
      Get.snackbar("Thất bại", result, snackPosition: SnackPosition.BOTTOM);
    }
  }

  //  Xử lí đăng nhập
  Future<void> handleLogin(String email, String password) async {
    try {
      isLoading.value = true;
      String? token = await _authService.login(email, password);

      if (token == null) {
        Get.snackbar(
          "Lỗi",
          "Email hoặc mật khẩu không đúng",
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      // Nếu lấy được token, tiếp tục lấy profile
      final userProfile = await _authService.getProfile(token);
      if (userProfile != null) {
        currentUser.value = userProfile;
        Get.offAllNamed('/home');
      } else {
        Get.snackbar(
          "Lỗi hệ thống",
          "Đăng nhập thành công nhưng không thể lấy thông tin người dùng",
          backgroundColor: Colors.orange,
        );
      }
    } finally {
      isLoading.value = false;
    }
  }
}
