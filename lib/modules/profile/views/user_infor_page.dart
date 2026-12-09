import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/profile/controllers/user_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserInfoPage extends StatefulWidget {
  const UserInfoPage({super.key});

  @override
  State<UserInfoPage> createState() => _UserInfoPageState();
}

class _UserInfoPageState extends State<UserInfoPage> {
  final Color primaryColor = const Color(0xFF2211C2);

  //  Biến giữ kết quả Future để tránh gọi lại API khi build lại trang
  late Future<UserModel?> _userFuture;

  // Biến cục bộ để lưu dữ liệu nhằm phục vụ việc chỉnh sửa trên Form
  UserModel? _localUser;

  @override
  void initState() {
    super.initState();
    // Khởi tạo Future một lần duy nhất tại đây
    _userFuture = _loadDataOnce();
  }

  // Hàm giúp tách biệt việc gán dữ liệu cục bộ
  Future<UserModel?> _loadDataOnce() async {
    try {
      String? uid = Get.find<AuthController>().currentUser.value?.id;
      
      if (uid == null) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        uid = prefs.getString('user_id');
      }

      if (uid == null) return null;

      // Gọi hàm lấy dữ liệu từ UserController
      UserModel? fetchedUser = await UserController().getUserInfo(uid);

      // Gán vào biến cục bộ để sử dụng trong các TextFormField
      _localUser = fetchedUser;

      return fetchedUser;
    } catch (e) {
      debugPrint("Lỗi nạp dữ liệu: $e");
      return null;
    }
  }

  // Cập nhật thông tin người dùng
  void _updateProfile() async {
    if (_localUser == null) return;

    // Hiển thị vòng xoay loading bằng Dialog
    Get.dialog(
      const Center(child: CircularProgressIndicator(color: Colors.white)),
      barrierDismissible: false,
    );

    bool isSuccess = await UserController().updateUserInfo(_localUser!);

    Get.back(); // Đóng loading dialog

    if (isSuccess) {
      Get.snackbar("Thành công", "Đã cập nhật thông tin cá nhân",
          backgroundColor: Colors.green, colorText: Colors.white);
      // Quay lại trang trước sau 1.5 giây
      Future.delayed(const Duration(milliseconds: 1500), () => Get.back());
    } else {
      Get.snackbar("Thất bại", "Không thể lưu thông tin. Vui lòng thử lại.",
          backgroundColor: Colors.redAccent, colorText: Colors.white);
    }
  }

  @override
  Widget build(BuildContext context) {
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
          onPressed: () => Get.back(),
        ),
      ),
      // Sử dụng FutureBuilder để tự động quản lý trạng thái nạp dữ liệu
      body: FutureBuilder<UserModel?>(
        future: _userFuture,
        builder: (context, snapshot) {
          // Trạng thái đang tải 
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildShimmerLoading();
          }

          // Trạng thái có lỗi hoặc không tìm thấy User
          if (snapshot.hasError || _localUser == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("Không thể tải thông tin người dùng."),
                  TextButton(
                      onPressed: () => setState(() {
                            _userFuture = _loadDataOnce();
                          }),
                      child: const Text("Thử lại"))
                ],
              ),
            );
          }

          //  Trạng thái hiển thị giao diện khi đã có dữ liệu
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                _buildAvatarHeader(_localUser?.fullName),
                const SizedBox(height: 35),
                _buildEditField(
                  label: "Họ và tên",
                  initialValue: _localUser!.fullName ?? "",
                  icon: Icons.person_pin_outlined,
                  onChanged: (val) => _localUser!.fullName = val,
                ),
                _buildEditField(
                  label: "Địa chỉ Email",
                  initialValue: _localUser!.email ?? "",
                  icon: Icons.alternate_email_rounded,
                  readOnly: true, 
                ),
                _buildEditField(
                  label: "Mã số thuế (MST)",
                  initialValue: _localUser!.mst ?? "",
                  icon: Icons.badge_outlined,
                  onChanged: (val) => _localUser!.mst = val,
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
          );
        },
      ),
    );
  }

  // Wigets phụ

  Widget _buildAvatarHeader(String? name) {
    return Column(
      children: [
        CircleAvatar(
          radius: 55,
          backgroundColor: primaryColor.withOpacity(0.1),
          child: Icon(Icons.account_circle, size: 80, color: primaryColor),
        ),
        const SizedBox(height: 15),
        Text(name ?? "Người dùng EzBiz",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildEditField({
    required String label,
    required String initialValue,
    required IconData icon,
    bool readOnly = false,
    Function(String)? onChanged,
  }) {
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

  Widget _buildShimmerLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Column(
            children: [
              const ShimmerPlaceholder(
                width: 110,
                height: 110,
                borderRadius: 55,
              ),
              const SizedBox(height: 15),
              const ShimmerPlaceholder(
                width: 150,
                height: 20,
                borderRadius: 4,
              ),
            ],
          ),
          const SizedBox(height: 35),
          _buildShimmerField(),
          _buildShimmerField(),
          _buildShimmerField(),
          const SizedBox(height: 40),
          const ShimmerPlaceholder(
            width: double.infinity,
            height: 58,
            borderRadius: 18,
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 8),
            child: ShimmerPlaceholder(
              width: 80,
              height: 14,
              borderRadius: 4,
            ),
          ),
          const ShimmerPlaceholder(
            width: double.infinity,
            height: 58,
            borderRadius: 18,
          ),
        ],
      ),
    );
  }
}

class ShimmerPlaceholder extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerPlaceholder({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<ShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
          ),
        );
      },
    );
  }
}
