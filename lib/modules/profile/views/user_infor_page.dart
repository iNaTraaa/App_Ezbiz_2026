import 'package:firebase_auth/firebase_auth.dart'; // Thêm để lấy UID hiện tại
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/profile/controllers/user_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class UserInfoPage extends StatefulWidget {
  const UserInfoPage({super.key});

  @override
  State<UserInfoPage> createState() => _UserInfoPageState();
}

class _UserInfoPageState extends State<UserInfoPage> {
  final Color primaryColor = const Color(0xFF2211C2);

  UserModel? user; // Chuyển thành nullable
  bool _isPageLoading = true; // Trạng thái tải trang ban đầu

  @override
  void initState() {
    super.initState();
    _fetchUserData(); // Gọi hàm lấy dữ liệu ngay khi khởi tạo
  }

  // --- HÀM LẤY THÔNG TIN TỪ FIREBASE ---
  Future<void> _fetchUserData() async {
    try {
      String? uid = FirebaseAuth.instance.currentUser?.uid;
      print("FirebaseAuth UID hiện tại: $uid");

      if (uid != null) {
        UserModel? fetchedUser = await UserController().getUserInfo(uid);

        if (fetchedUser != null && fetchedUser.id != null) {
          setState(() {
            user = fetchedUser;
            _isPageLoading = false;
          });
          print("Đã tải user: ${user!.fullName}, ID: ${user!.id}");
        } else {
          _handleError("Không thể lấy dữ liệu chi tiết từ Firestore.");
        }
      } else {
        _handleError("Bạn chưa đăng nhập vào EzBiz!"); //
      }
    } catch (e) {
      _handleError("Lỗi hệ thống: $e");
    }
  }

  void _handleError(String message) {
    setState(() => _isPageLoading = false);
    Get.snackbar("Thông báo", message,
        backgroundColor: Colors.orange, colorText: Colors.white);
  }

  // --- HÀM CẬP NHẬT THÔNG TIN (GIỮ NGUYÊN LOGIC CŨ) ---
  void _updateProfile() async {
    if (user == null) {
      print("!!! LỖI: Đối tượng user đang bị null");
      return;
    }

    print("--- KIỂM TRA DỮ LIỆU TRƯỚC KHI LƯU ---");
    print("Tên: ${user!.fullName}");
    print("MST: ${user!.mst}");
    print("AI Profile: ${user!.aiProfile}");

    Get.dialog(
      const Center(child: CircularProgressIndicator(color: Colors.white)),
      barrierDismissible: false,
    );

    // Gọi service
    bool isSuccess = await UserController().updateUserInfo(user!);

    Get.back(); // Đóng loading

    if (isSuccess) {
      print("=> Kết quả: Lưu thành công");
      Get.snackbar("Thành công", "Đã cập nhật thông tin",
          backgroundColor: Colors.green, colorText: Colors.white);
      Future.delayed(const Duration(milliseconds: 1500), () => Get.back());
    } else {
      print("=> Kết quả: Lưu thất bại (Kiểm tra lỗi ở DatabaseService)");
      Get.snackbar(
          "Thất bại", "Lỗi khi lưu thông tin. Xem Console để biết chi tiết.",
          backgroundColor: Colors.redAccent, colorText: Colors.white);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Nếu đang tải dữ liệu thì hiện vòng xoay ở giữa màn hình
    if (_isPageLoading) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator(color: primaryColor)),
      );
    }

    // Nếu không có dữ liệu user sau khi tải
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Thông tin cá nhân")),
        body: const Center(
            child: Text("Không thể tải thông tin. Vui lòng thử lại.")),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Thông tin cá nhân",
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            onPressed: () => Get.back()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _buildAvatarHeader(),
            const SizedBox(height: 35),
            _buildEditField(
              label: "Họ và tên",
              initialValue: user!.fullName ?? "",
              icon: Icons.person_pin_outlined,
              onChanged: (val) => user!.fullName = val,
            ),
            _buildEditField(
              label: "Địa chỉ Email",
              initialValue: user!.email ?? "",
              icon: Icons.alternate_email_rounded,
              readOnly: true, // Email không cho sửa
            ),
            _buildEditField(
              label: "Mã số thuế (MST)",
              initialValue: user!.mst ?? "",
              icon: Icons.badge_outlined,
              onChanged: (val) => user!.mst = val,
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton(
                onPressed: _updateProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
                child: const Text("LƯU THÔNG TIN",
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- CÁC WIDGET PHỤ (GIỮ NGUYÊN NHƯ BẢN TRƯỚC) ---
  Widget _buildAvatarHeader() {
    return Column(
      children: [
        CircleAvatar(
          radius: 55,
          backgroundColor: primaryColor.withOpacity(0.1),
          child: Icon(Icons.account_circle, size: 80, color: primaryColor),
        ),
        const SizedBox(height: 15),
        Text(user?.fullName ?? "Người dùng EzBiz",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildEditField(
      {required String label,
      required String initialValue,
      required IconData icon,
      bool readOnly = false,
      int maxLines = 1,
      Function(String)? onChanged}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[700])),
          ),
          TextFormField(
            initialValue: initialValue,
            readOnly: readOnly,
            maxLines: maxLines,
            onChanged: onChanged,
            decoration: InputDecoration(
              filled: true,
              fillColor: readOnly ? Colors.grey[50] : Colors.white,
              prefixIcon: Icon(icon, color: primaryColor, size: 20),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: Colors.grey.shade200)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: Colors.grey.shade200)),
            ),
          ),
        ],
      ),
    );
  }
}
