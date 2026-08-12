import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:ezbiz/modules/profile/controllers/user_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Trang này dùng để cấu hình thông tin thanh toán của người dùng
// Bao gồm: ví MoMo và tài khoản ngân hàng
class PaymentSettingsPage extends StatefulWidget {
  const PaymentSettingsPage({super.key});

  @override
  State<PaymentSettingsPage> createState() => _PaymentSettingsPageState();
}

// Lớp này quản lý trạng thái của trang cấu hình thanh toán
class _PaymentSettingsPageState extends State<PaymentSettingsPage> {
  // Key dùng để kiểm tra form hợp lệ trước khi lưu
  final _formKey = GlobalKey<FormState>();

  // Màu hồng đặc trưng của MoMo
  final Color momoColor = const Color(0xFFA50064);

  // Controller để điều khiển ô nhập tên chủ tài khoản ngân hàng
  final TextEditingController _bankOwnerController = TextEditingController();

  // Controller để điều khiển ô nhập tên chủ ví MoMo
  final TextEditingController _momoOwnerController = TextEditingController();

  // Controller để điều khiển ô tìm kiếm ngân hàng
  final TextEditingController _searchController = TextEditingController();

  // Dùng để biết khi nào người dùng rời khỏi ô số tài khoản ngân hàng
  final FocusNode _bankNoFocusNode = FocusNode();

  // Dùng để biết khi nào người dùng rời khỏi ô số MoMo
  final FocusNode _momoNoFocusNode = FocusNode();

  // Thông tin người dùng hiện tại
  UserModel? user;

  // Đang tải dữ liệu hay không
  bool _isLoading = true;

  // Đang xác thực tài khoản ngân hàng hay không
  bool _isVerifyingBank = false;

  // Đang xác thực số MoMo hay không
  bool _isVerifyingMomo = false;

  // Lỗi khi xác thực ngân hàng (nếu có)
  String? _bankError;

  // Lỗi khi xác thực MoMo (nếu có)
  String? _momoError;

  // Danh sách tất cả ngân hàng
  List<dynamic> _banks = [];

  // Danh sách ngân hàng sau khi lọc theo từ khóa
  List<dynamic> _filteredBanks = [];

  // Đang tải danh sách ngân hàng hay không
  bool _isBanksLoading = true;

  // Hàm này chạy khi trang được tạo
  // Tải thông tin thanh toán và danh sách ngân hàng
  @override
  void initState() {
    super.initState();
    _loadPaymentData();
    _fetchBankList();
    _bankNoFocusNode.addListener(_onBankFocusChange);
    _momoNoFocusNode.addListener(_onMomoFocusChange);
  }

  // Hàm này chạy khi trang bị đóng
  // Giải phóng bộ nhớ cho các controller
  @override
  void dispose() {
    _bankNoFocusNode.dispose();
    _momoNoFocusNode.dispose();
    _bankOwnerController.dispose();
    _momoOwnerController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // Khi người dùng rời khỏi ô số tài khoản ngân hàng
  // Tự động gọi API để xác thực và lấy tên chủ tài khoản
  void _onBankFocusChange() {
    if (!_bankNoFocusNode.hasFocus &&
        user?.bankName != null &&
        user?.bankNo != null &&
        user!.bankNo!.length > 5) {
      _verifyAndFillBank();
    }
  }

  // Khi người dùng rời khỏi ô số MoMo
  // Tự động gọi API để xác thực và lấy tên chủ ví
  void _onMomoFocusChange() {
    if (!_momoNoFocusNode.hasFocus &&
        user?.momoNo != null &&
        user!.momoNo!.length >= 10) {
      _verifyAndFillMomo();
    }
  }

  // Lấy danh sách ngân hàng (ưu tiên đọc từ cache SharedPreferences trước)
  Future<void> _fetchBankList() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? cachedBanksJson = prefs.getString('cached_bank_list');

    if (cachedBanksJson != null) {
      try {
        List<dynamic> cachedData = jsonDecode(cachedBanksJson);
        setState(() {
          _banks = cachedData;
          _filteredBanks = _banks;
          _isBanksLoading = false; // Tắt loading ngay vì đã có dữ liệu cache
        });
    
      } catch (e) {
    
      }
    }

    // Gọi API ngầm để kiểm tra và cập nhật danh sách ngân hàng
    _syncBanksFromApi(prefs);
  }

  // Đồng bộ ngầm danh sách ngân hàng từ API và đối chiếu thay đổi
  Future<void> _syncBanksFromApi(SharedPreferences prefs) async {
    try {
      final String baseUrl = dotenv.env['baseUrl'] ?? '';
      final response = await http
          .get(Uri.parse('$baseUrl/banks'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        List<dynamic> apiData = jsonDecode(response.body);
        List<dynamic> newBanks =
            apiData.where((b) => b['code'] != 'MOMO').toList();

        String newBanksJson = jsonEncode(newBanks);
        String? oldBanksJson = prefs.getString('cached_bank_list');

        // Nếu dữ liệu mới khác dữ liệu cũ (hoặc chưa có dữ liệu )
        if (newBanksJson != oldBanksJson) {
          await prefs.setString('cached_bank_list', newBanksJson);

          if (mounted) {
            setState(() {
              _banks = newBanks;
              _filteredBanks = _banks;
              _isBanksLoading = false;
            });
          }
        } else {

        }
      }
    } catch (e) {

      if (_banks.isEmpty && mounted) {
        setState(() => _isBanksLoading = false);
      }
    }
  }

  // Xác thực số tài khoản ngân hàng qua API
  // Nếu đúng thì tự động điền tên chủ tài khoản
  // Nếu sai thì hiển thị lỗi
  Future<void> _verifyAndFillBank() async {
    setState(() {
      _isVerifyingBank = true;
      _bankError = null;
    });
    final name = await _requestVerify('verify-bank', {
      'bank_code': user!.bankName,
      'account_number': user!.bankNo,
    });
    setState(() {
      _isVerifyingBank = false;
      if (name != null) {
        _bankOwnerController.text = name;
        user?.bankOwner = name;
      } else {
        _bankOwnerController.clear();
        user?.bankOwner = null; // Xóa thông tin để ẩn ô nhập
        _bankError = "Không tìm thấy tài khoản ngân hàng này";
      }
    });
  }

  // Xác thực số MoMo qua API
  // Nếu đúng thì tự động điền tên chủ ví
  // Nếu sai thì hiển thị lỗi
  Future<void> _verifyAndFillMomo() async {
    if (user?.momoNo == null || user!.momoNo!.isEmpty) return;
    setState(() {
      _isVerifyingMomo = true;
      _momoError = null;
    });
    final name = await _requestVerify('verify-bank', {
      'bank_code': 'MOMO',
      'account_number': user!.momoNo,
    });
    if (!mounted) return;
    setState(() {
      _isVerifyingMomo = false;
      if (name != null) {
        _momoOwnerController.text = name;
        user?.momoOwner = name;
      } else {
        _momoOwnerController.clear();
        user?.momoOwner = null; // Xóa thông tin để ẩn ô nhập
        _momoError = "Số MoMo chưa kích hoạt hoặc sai";
      }
    });
  }

  // Gọi API để xác thực tài khoản
  // Trả về tên chủ tài khoản nếu đúng, null nếu sai
  Future<String?> _requestVerify(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    try {
      final String baseUrl = dotenv.env['baseUrl'] ?? '';
      final res = await http
          .post(
            Uri.parse('$baseUrl/$endpoint'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return jsonDecode(res.body)['account_name'];
    } catch (e) {
      debugPrint(e.toString());
    }
    return null;
  }

  // Tải thông tin thanh toán của người dùng từ Firestore
  Future<void> _loadPaymentData() async {
    // Thử lấy uid từ AuthController
    String? uid = Get.find<AuthController>().currentUser.value?.id;

    // Nếu bị null (do AuthController chưa load xong profile lúc khởi động), thử lấy từ SharedPreferences
    if (uid == null) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      uid = prefs.getString('user_id');
    }

    if (uid != null) {
      UserModel? fetchedUser = await UserController().getUserInfo(uid);
      setState(() {
        user =
            fetchedUser ??
            UserModel(
              id: uid,
              fullName:
                  Get.find<AuthController>().currentUser.value?.fullName ?? "",
              email: Get.find<AuthController>().currentUser.value?.email ?? "",
            );
        _bankOwnerController.text = user?.bankOwner ?? "";
        _momoOwnerController.text = user?.momoOwner ?? "";
        _isLoading = false;
      });
    } else {
      print(">>> [PaymentSettingsPage] Không thể tìm thấy uid");
      setState(() {
        _isLoading = false;
      });
      Get.snackbar(
        "Lỗi",
        "Không thể xác định thông tin tài khoản. Vui lòng đăng nhập lại.",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    }
  }

  // Hiển thị bảng chọn ngân hàng
  // Có thể tìm kiếm theo tên hoặc mã ngân hàng
  void _showBankSearch() {
    _searchController.clear();
    setState(() => _filteredBanks = _banks);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => DraggableScrollableSheet(
          initialChildSize: 0.8,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) => Column(
            children: [
              Container(
                height: 5,
                width: 40,
                margin: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: "Tìm theo tên hoặc mã ngân hàng...",
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) {
                    setModalState(() {
                      final query = val.toLowerCase();
                      _filteredBanks = _banks.where((b) {
                        final name = (b['name'] ?? "").toString().toLowerCase();
                        final shortName = (b['short_name'] ?? "")
                            .toString()
                            .toLowerCase();
                        final code = (b['code'] ?? "").toString().toLowerCase();
                        return name.contains(query) ||
                            shortName.contains(query) ||
                            code.contains(query);
                      }).toList();
                    });
                  },
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: _filteredBanks.length,
                  itemBuilder: (context, i) {
                    final b = _filteredBanks[i];
                    final String logoUrl = b['logo_url'] ?? "";
                    final String bankId =
                        b['bin']?.toString() ?? b['code']?.toString() ?? "";

                    return ListTile(
                      leading: SizedBox(
                        width: 45,
                        child: CachedNetworkImage(
                          imageUrl: logoUrl,
                          placeholder: (c, u) =>
                              const CircularProgressIndicator(strokeWidth: 2),
                          errorWidget: (c, u, e) =>
                              const Icon(Icons.account_balance),
                        ),
                      ),
                      title: Text(
                        b['short_name'] ?? b['code'] ?? "N/A",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        b['name'] ?? "",
                        style: const TextStyle(fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        setState(() {
                          user?.bankName = bankId;
                          _bankError = null;
                          // Khi đổi ngân hàng, xóa chủ tài khoản cũ để ẩn ô nhập
                          user?.bankOwner = null;
                          _bankOwnerController.clear();
                        });
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Xây dựng giao diện chính của trang
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Cấu hình thanh toán"),
        centerTitle: true,
      ),
      body: _isLoading
          ? _buildShimmerLoading()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Phần cấu hình ví MoMo
                    _buildSectionHeader("VÍ MOMO", momoColor),

                    _buildValidatedField(
                      label: "Số điện thoại MoMo",
                      initialValue: user?.momoNo ?? "",
                      icon: Icons.phone_android,
                      focusNode: _momoNoFocusNode,
                      errorText: _momoError,
                      onChanged: (val) {
                        setState(() {
                          user?.momoNo = val;
                          // Khi người dùng đang sửa số, ẩn ngay ô tên chủ ví
                          user?.momoOwner = null;
                          _momoOwnerController.clear();
                          if (_momoError != null) _momoError = null;
                        });
                      },
                    ),

                    // CHỈ HIỂN THỊ khi đang xác thực hoặc khi đã có tên chủ ví
                    if (_isVerifyingMomo ||
                        (user?.momoOwner != null && user!.momoOwner!.isNotEmpty))
                      _buildValidatedField(
                        label: "Chủ ví MoMo",
                        controller: _momoOwnerController,
                        icon: Icons.person,
                        readOnly: true,
                        suffixIcon: _isVerifyingMomo
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 20,
                              ),
                        validator: (val) {
                          bool isBankProvided =
                              _bankOwnerController.text.isNotEmpty &&
                              user?.bankName != null;
                          if (!isBankProvided && (val == null || val.isEmpty)) {
                            return "Vui lòng xác thực MoMo hoặc Ngân hàng";
                          }
                          return null;
                        },
                        onChanged: (val) {},
                      ),

                    const SizedBox(height: 30),

                    // Phần cấu hình ngân hàng
                    _buildSectionHeader("NGÂN HÀNG (VIETQR)", Colors.blue.shade800),

                    _buildBankPickerTrigger(),
                    const SizedBox(height: 15),

                    _buildValidatedField(
                      label: "Số tài khoản",
                      initialValue: user?.bankNo ?? "",
                      icon: Icons.numbers,
                      focusNode: _bankNoFocusNode,
                      errorText: _bankError,
                      onChanged: (val) {
                        setState(() {
                          user?.bankNo = val;
                          // Khi người dùng đang sửa STK, ẩn ngay ô tên chủ tài khoản
                          user?.bankOwner = null;
                          _bankOwnerController.clear();
                          if (_bankError != null) _bankError = null;
                        });
                      },
                    ),

                    // CHỈ HIỂN THỊ khi đang xác thực hoặc khi đã có tên chủ tài khoản
                    if (_isVerifyingBank ||
                        (user?.bankOwner != null && user!.bankOwner!.isNotEmpty))
                      _buildValidatedField(
                        label: "Chủ tài khoản ",
                        controller: _bankOwnerController,
                        icon: Icons.person,
                        readOnly: true,
                        suffixIcon: _isVerifyingBank
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 20,
                              ),
                        validator: (val) {
                          bool isMomoProvided = _momoOwnerController.text.isNotEmpty;
                          if (!isMomoProvided && (val == null || val.isEmpty)) {
                            return "Vui lòng xác thực Ngân hàng hoặc MoMo";
                          }
                          return null;
                        },
                        onChanged: (val) {},
                      ),

                    const SizedBox(height: 40),
                    _buildSaveButton(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildBankPickerTrigger() {
    final sel = _banks.firstWhere(
      (b) => (b['bin']?.toString() ?? b['code']?.toString()) == user?.bankName,
      orElse: () => null,
    );
    return InkWell(
      onTap: _isBanksLoading ? null : _showBankSearch,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            if (sel != null)
              CachedNetworkImage(
                imageUrl: sel['logo_url'] ?? "",
                width: 30,
                errorWidget: (c, u, e) => const Icon(Icons.account_balance),
              )
            else
              const Icon(Icons.account_balance, color: Colors.grey),
            const SizedBox(width: 15),
            Expanded(
              child: Text(
                sel != null
                    ? "${sel['short_name']}"
                    : (_isBanksLoading
                          ? "Đang tải danh sách..."
                          : "Chọn ngân hàng..."),
                style: TextStyle(
                  color: sel != null ? Colors.black : Colors.grey,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }

  Widget _buildValidatedField({
    required String label,
    String? initialValue,
    TextEditingController? controller,
    FocusNode? focusNode,
    Widget? suffixIcon,
    String? errorText,
    required IconData icon,
    bool readOnly = false,
    Function(String)? onChanged,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 15),
      child: TextFormField(
        controller: controller,
        initialValue: controller == null ? initialValue : null,
        focusNode: focusNode,
        readOnly: readOnly,
        onChanged: onChanged,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          suffixIcon: suffixIcon,
          errorText: errorText,
          filled: true,
          fillColor: readOnly ? Colors.grey.shade100 : Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.blue),
          ),
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        onPressed: _savePaymentSettings,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: const Text(
          "LƯU CẤU HÌNH",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  void _savePaymentSettings() async {
    setState(() {});
    if (_formKey.currentState!.validate()) {
      Get.dialog(
        const Center(child: CircularProgressIndicator(color: Colors.white)),
        barrierDismissible: false,
      );
      bool success = await UserController().updateUserInfo(user!);
      Get.back();
      if (success) {
        Get.back(result: true);
        Get.snackbar(
          "Thành công",
          "Đã cập nhật thông tin thanh toán",
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
      }
    }
  }

  Widget _buildSectionHeader(String title, Color color) {
    return Row(
      children: [
        Container(width: 4, height: 20, color: color),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildShimmerLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildShimmerSectionHeader(),
          const SizedBox(height: 15),
          _buildShimmerField(height: 60),
          const SizedBox(height: 30),
          _buildShimmerSectionHeader(),
          const SizedBox(height: 15),
          _buildShimmerField(height: 55),
          const SizedBox(height: 15),
          _buildShimmerField(height: 60),
          const SizedBox(height: 40),
          const ShimmerPlaceholder(
            width: double.infinity,
            height: 55,
            borderRadius: 15,
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerSectionHeader() {
    return Row(
      children: [
        const ShimmerPlaceholder(width: 4, height: 20, borderRadius: 2),
        const SizedBox(width: 10),
        const ShimmerPlaceholder(width: 120, height: 16, borderRadius: 4),
      ],
    );
  }

  Widget _buildShimmerField({required double height}) {
    return ShimmerPlaceholder(
      width: double.infinity,
      height: height,
      borderRadius: 12,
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
