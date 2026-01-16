import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/models/user_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class PaymentSettingsPage extends StatefulWidget {
  const PaymentSettingsPage({super.key});

  @override
  State<PaymentSettingsPage> createState() => _PaymentSettingsPageState();
}

class _PaymentSettingsPageState extends State<PaymentSettingsPage> {
  final _formKey = GlobalKey<FormState>(); // Key để quản lý Form
  final Color momoColor = const Color(0xFFA50064);

  UserModel? user;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPaymentData();
  }

  Future<void> _loadPaymentData() async {
    String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      UserModel? fetchedUser = await DatabaseService().getUserInfo(uid);
      setState(() {
        user = fetchedUser;
        _isLoading = false;
      });
    }
  }

  void _savePaymentSettings() async {
    // 1. Kiểm tra tính hợp lệ của Form
    if (_formKey.currentState!.validate()) {
      if (user == null) return;

      // 2. Hiện Loading Dialog
      Get.dialog(
        const Center(child: CircularProgressIndicator(color: Colors.white)),
        barrierDismissible: false,
      );

      // 3. Gọi DatabaseService cập nhật Firebase cho Na Tra
      bool success = await DatabaseService().updateUserInfo(user!);

      // 4. Đóng Loading Dialog TRƯỚC
      Get.back();

      if (success) {
        // 5. QUAN TRỌNG: Đóng trang Settings và trả về kết quả 'true' ngay lập tức
        Get.back(result: true);

        // 6. Hiển thị thông báo thành công (Snackbar sẽ hiện ở trang đích)
        Get.snackbar(
          "Thành công",
          "Đã cập nhật thông tin thanh toán EzBiz", //
          backgroundColor: Colors.green,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 2),
        );
      } else {
        Get.snackbar("Lỗi", "Không thể lưu dữ liệu. Vui lòng thử lại.",
            backgroundColor: Colors.redAccent, colorText: Colors.white);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar:
          AppBar(title: const Text("Cấu hình thanh toán"), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey, // Gán key cho Form
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionHeader("VÍ MOMO", momoColor),
              _buildValidatedField(
                label: "Số điện thoại MoMo",
                initialValue: user?.momoNo ?? "",
                icon: Icons.phone_android,
                validator: (val) {
                  if (val == null || val.isEmpty)
                    return "Vui lòng không bỏ trống số MoMo";
                  if (val.length < 10)
                    return "Số điện thoại phải có ít nhất 10 số";
                  return null;
                },
                onChanged: (val) => user?.momoNo = val,
              ),
              const SizedBox(height: 30),
              _buildSectionHeader("NGÂN HÀNG (VIETQR)", Colors.blue.shade800),
              _buildValidatedField(
                label: "Tên ngân hàng",
                initialValue: user?.bankName ?? "",
                icon: Icons.account_balance,
                validator: (val) =>
                    (val == null || val.isEmpty) ? "Nhập tên ngân hàng" : null,
                onChanged: (val) => user?.bankName = val,
              ),
              _buildValidatedField(
                label: "Số tài khoản",
                initialValue: user?.bankNo ?? "",
                icon: Icons.numbers,
                validator: (val) =>
                    (val == null || val.isEmpty) ? "Nhập số tài khoản" : null,
                onChanged: (val) => user?.bankNo = val,
              ),
              _buildValidatedField(
                label: "Tên chủ tài khoản (KHÔNG DẤU)",
                initialValue: user?.bankOwner ?? "",
                icon: Icons.person,
                validator: (val) => (val == null || val.isEmpty)
                    ? "Nhập tên chủ tài khoản"
                    : null,
                onChanged: (val) => user?.bankOwner = val,
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _savePaymentSettings,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15))),
                  child: const Text("LƯU CẤU HÌNH",
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(width: 4, height: 20, color: color),
          const SizedBox(width: 10),
          Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: color, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildValidatedField(
      {required String label,
      required String initialValue,
      required IconData icon,
      required String? Function(String?) validator,
      required Function(String) onChanged}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        initialValue: initialValue,
        onChanged: onChanged,
        validator: validator, // Bổ sung logic kiểm tra lỗi
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none),
          errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.red)),
        ),
      ),
    );
  }
}
