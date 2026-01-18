import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/models/user_model.dart';
import 'package:ezbiz/modules/warehouse/controllers/CRUD.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';

class PaymentSettingsPage extends StatefulWidget {
  const PaymentSettingsPage({super.key});

  @override
  State<PaymentSettingsPage> createState() => _PaymentSettingsPageState();
}

class _PaymentSettingsPageState extends State<PaymentSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final Color momoColor = const Color(0xFFA50064);

  final TextEditingController _bankOwnerController = TextEditingController();
  final TextEditingController _momoOwnerController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final FocusNode _bankNoFocusNode = FocusNode();
  final FocusNode _momoNoFocusNode = FocusNode();

  UserModel? user;
  bool _isLoading = true;
  bool _isVerifyingBank = false;
  bool _isVerifyingMomo = false;

  String? _bankError;
  String? _momoError;

  List<dynamic> _banks = [];
  List<dynamic> _filteredBanks = [];
  bool _isBanksLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPaymentData();
    _fetchBankList();
    _bankNoFocusNode.addListener(_onBankFocusChange);
    _momoNoFocusNode.addListener(_onMomoFocusChange);
  }

  @override
  void dispose() {
    _bankNoFocusNode.dispose();
    _momoNoFocusNode.dispose();
    _bankOwnerController.dispose();
    _momoOwnerController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // --- LOGIC XỬ LÝ FOCUS ---

  void _onBankFocusChange() {
    if (!_bankNoFocusNode.hasFocus &&
        user?.bankName != null &&
        user?.bankNo != null &&
        user!.bankNo!.length > 5) {
      _verifyAndFillBank();
    }
  }

  void _onMomoFocusChange() {
    if (!_momoNoFocusNode.hasFocus &&
        user?.momoNo != null &&
        user!.momoNo!.length >= 10) {
      _verifyAndFillMomo();
    }
  }

  // --- API CALLS ---

  Future<void> _fetchBankList() async {
    try {
      final response = await http.get(Uri.parse(
          'https://exemplary-unexaggerating-arron.ngrok-free.dev/banks'));
      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        setState(() {
          // LOẠI BỎ MOMO KHỎI DANH SÁCH NGÂN HÀNG
          _banks = data.where((b) => b['code'] != 'MOMO').toList();
          _filteredBanks = _banks;
          _isBanksLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isBanksLoading = false);
    }
  }

  Future<void> _verifyAndFillBank() async {
    setState(() {
      _isVerifyingBank = true;
      _bankError = null;
    });
    final name = await _requestVerify('verify-bank',
        {'bank_code': user!.bankName, 'account_number': user!.bankNo});
    setState(() {
      _isVerifyingBank = false;
      if (name != null) {
        _bankOwnerController.text = name;
        user?.bankOwner = name;
      } else {
        _bankOwnerController.clear();
        _bankError = "Không tìm thấy tài khoản ngân hàng này";
      }
    });
  }

  Future<void> _verifyAndFillMomo() async {
    setState(() {
      _isVerifyingMomo = true;
      _momoError = null;
    });
    final name = await _requestVerify(
        'verify-bank', {'bank_code': 'MOMO', 'account_number': user!.momoNo});
    setState(() {
      _isVerifyingMomo = false;
      if (name != null) {
        _momoOwnerController.text = name;
        user?.momoOwner = name;
      } else {
        _momoOwnerController.clear();
        _momoError = "Số MoMo chưa kích hoạt hoặc sai";
      }
    });
  }

  Future<String?> _requestVerify(
      String endpoint, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(
            Uri.parse(
                'https://exemplary-unexaggerating-arron.ngrok-free.dev/$endpoint'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return jsonDecode(res.body)['account_name'];
    } catch (e) {}
    return null;
  }

  Future<void> _loadPaymentData() async {
    String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      UserModel? fetchedUser = await DatabaseService().getUserInfo(uid);
      setState(() {
        user = fetchedUser;
        _bankOwnerController.text = user?.bankOwner ?? "";
        _momoOwnerController.text = user?.momoOwner ?? "";
        _isLoading = false;
      });
    }
  }

  // --- UI: SEARCHABLE BOTTOM SHEET ---

  void _showBankSearch() {
    _searchController.clear();
    setState(() => _filteredBanks = _banks);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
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
                      borderRadius: BorderRadius.circular(5))),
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
                        borderSide: BorderSide.none),
                  ),
                  onChanged: (val) {
                    setModalState(() {
                      final query = val.toLowerCase();
                      _filteredBanks = _banks.where((b) {
                        final name = (b['name'] ?? "").toString().toLowerCase();
                        final shortName =
                            (b['short_name'] ?? "").toString().toLowerCase();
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
                      title: Text(b['short_name'] ?? b['code'] ?? "N/A",
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(b['name'] ?? "",
                          style: const TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      onTap: () {
                        setState(() {
                          user?.bankName = bankId;
                          _bankError = null;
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
          key: _formKey,
          child: Column(
            children: [
              _buildSectionHeader("VÍ MOMO", momoColor),
              _buildValidatedField(
                label: "Số điện thoại MoMo",
                initialValue: user?.momoNo ?? "",
                icon: Icons.phone_android,
                focusNode: _momoNoFocusNode,
                errorText: _momoError,
                onChanged: (val) {
                  user?.momoNo = val;
                  if (_momoError != null) setState(() => _momoError = null);
                },
              ),
              _buildValidatedField(
                label: "Chủ ví MoMo",
                controller: _momoOwnerController,
                icon: Icons.person,
                readOnly: true,
                suffixIcon: _isVerifyingMomo
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : (user?.momoOwner != null
                        ? const Icon(Icons.check_circle,
                            color: Colors.green, size: 20)
                        : null),
                validator: (val) => (val == null || val.isEmpty)
                    ? "Vui lòng nhập số MoMo đúng"
                    : null,
                onChanged: (val) {},
              ),
              const SizedBox(height: 30),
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
                  user?.bankNo = val;
                  if (_bankError != null) setState(() => _bankError = null);
                },
              ),
              _buildValidatedField(
                label: "Chủ tài khoản ",
                controller: _bankOwnerController,
                icon: Icons.person,
                readOnly: true,
                suffixIcon: _isVerifyingBank
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : (user?.bankOwner != null
                        ? const Icon(Icons.check_circle,
                            color: Colors.green, size: 20)
                        : null),
                validator: (val) => (val == null || val.isEmpty)
                    ? "Vui lòng nhập STK đúng"
                    : null,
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

  // --- HELPER WIDGETS ---

  Widget _buildBankPickerTrigger() {
    final sel = _banks.firstWhere(
        (b) =>
            (b['bin']?.toString() ?? b['code']?.toString()) == user?.bankName,
        orElse: () => null);
    return InkWell(
      onTap: _isBanksLoading ? null : _showBankSearch,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300)),
        child: Row(
          children: [
            if (sel != null)
              CachedNetworkImage(
                  imageUrl: sel['logo_url'] ?? "",
                  width: 30,
                  errorWidget: (c, u, e) => const Icon(Icons.account_balance))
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
                        color: sel != null ? Colors.black : Colors.grey))),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }

  Widget _buildValidatedField(
      {required String label,
      String? initialValue,
      TextEditingController? controller,
      FocusNode? focusNode,
      Widget? suffixIcon,
      String? errorText,
      required IconData icon,
      bool readOnly = false,
      Function(String)? onChanged,
      String? Function(String?)? validator}) {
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
              borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.blue)),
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
                    borderRadius: BorderRadius.circular(15))),
            child: const Text("LƯU CẤU HÌNH",
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold))));
  }

  void _savePaymentSettings() async {
    if (_formKey.currentState!.validate()) {
      Get.dialog(
          const Center(child: CircularProgressIndicator(color: Colors.white)),
          barrierDismissible: false);
      bool success = await DatabaseService().updateUserInfo(user!);
      Get.back();
      if (success) {
        Get.back(result: true);
        Get.snackbar("Thành công", "Đã cập nhật thông tin thanh toán",
            backgroundColor: Colors.green, colorText: Colors.white);
      }
    }
  }

  Widget _buildSectionHeader(String title, Color color) {
    return Row(children: [
      Container(width: 4, height: 20, color: color),
      const SizedBox(width: 10),
      Text(title,
          style: TextStyle(
              fontWeight: FontWeight.bold, color: color, fontSize: 14))
    ]);
  }
}
