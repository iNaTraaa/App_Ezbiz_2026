import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/profile/models/subscription_checkout_model.dart';
import 'package:ezbiz/modules/profile/models/subscription_plan_model.dart';
import 'package:ezbiz/modules/profile/services/subscription_service.dart';
import 'package:ezbiz/modules/profile/views/subscription_payment_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

enum SubscriptionViewMode {
  currentActivePlan,
  pricingTable,
}

class SubscriptionPlanPage extends StatefulWidget {
  const SubscriptionPlanPage({super.key});

  @override
  State<SubscriptionPlanPage> createState() => _SubscriptionPlanPageState();
}

class _SubscriptionPlanPageState extends State<SubscriptionPlanPage> {
  final PageController _pageController =
      PageController(viewportFraction: 0.88, initialPage: 0);

  int _currentPage = 0;
  bool _isLoading = true;

  SubscriptionViewMode _viewMode = SubscriptionViewMode.pricingTable;
  MySubscriptionStatusModel? _myStatus;
  List<SubscriptionPlanModel> _plans = [];

  @override
  void initState() {
    super.initState();
    _initSubscriptionFlow();
  }

  Future<void> _initSubscriptionFlow() async {
    setState(() => _isLoading = true);

    try {
      final status = await SubscriptionService.fetchMyStatus();
      if (!mounted) return;

      _myStatus = status;

      if (status != null &&
          status.hasActivePlan &&
          status.currentPlanDetails != null) {
        setState(() {
          _viewMode = SubscriptionViewMode.currentActivePlan;
          _isLoading = false;
        });
      } else {
        await _fetchPricingPlans(switchToPricing: true);
      }
    } catch (e) {
      print("Lỗi _initSubscriptionFlow: $e");
      await _fetchPricingPlans(switchToPricing: true);
    }
  }

  // Kiểm tra gói có trùng với gói người dùng đang sử dụng hay không
  bool _isCurrentPlan(SubscriptionPlanModel plan) {
    if (_myStatus == null || !_myStatus!.hasActivePlan) {
      return false;
    }

    final currentDetails = _myStatus!.currentPlanDetails;
    final currentPlanId = currentDetails?.planId.trim().toLowerCase() ?? '';
    final currentPlanType = _myStatus!.planType.trim().toLowerCase();
    final currentPlanName = currentDetails?.name.trim().toLowerCase() ?? '';

    final planId = plan.planId.trim().toLowerCase();
    final id = plan.id.trim().toLowerCase();
    final planName = plan.name.trim().toLowerCase();

    // Khớp theo planId hoặc id
    if (currentPlanId.isNotEmpty &&
        (planId == currentPlanId || id == currentPlanId)) {
      return true;
    }

    // Khớp theo planType (ví dụ 'trial', 'pro',...)
    if (currentPlanType.isNotEmpty &&
        (planId == currentPlanType || id == currentPlanType)) {
      return true;
    }

    // Khớp theo tên gói nếu cùng tên
    if (currentPlanName.isNotEmpty && planName == currentPlanName) {
      return true;
    }

    // Nếu người dùng đã có gói dịch vụ đang hoạt động, không hiển thị lại gói dùng thử (trial)
    if (planId == 'trial' || plan.price == 0) {
      return true;
    }

    return false;
  }

  // Fetch danh sách gói dịch vụ
  Future<void> _fetchPricingPlans({bool switchToPricing = false}) async {
    final data = await SubscriptionService.fetchPlans();
    if (!mounted) return;

    // Lọc bỏ gói người dùng đang sử dụng khỏi danh sách hiển thị
    final filteredPlans = data.where((plan) => !_isCurrentPlan(plan)).toList();

    setState(() {
      _plans = filteredPlans;
      if (switchToPricing) {
        _viewMode = SubscriptionViewMode.pricingTable;
      }
      _isLoading = false;
      _currentPage = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(0);
        }
      });
    });
  }

  String _formatPrice(double price) {
    if (price == 0) return "Miễn phí";
    final formatter = NumberFormat("#,###", "vi_VN");
    return formatter.format(price).replaceAll(",", ".");
  }

  String _formatPeriod(num price, int durationMonths) {
    if (price == 0) {
      return durationMonths > 0 ? "/ $durationMonths Tháng" : "14 Ngày";
    }
    if (durationMonths >= 12) {
      return "đ / Năm";
    }
    return "đ / Tháng";
  }

  String _formatDate(String isoString) {
    if (isoString.isEmpty) return "Không thời hạn";
    try {
      final dt = DateTime.parse(isoString).toLocal();
      return DateFormat("dd/MM/yyyy").format(dt);
    } catch (_) {
      return isoString;
    }
  }

  String _getBadgeText(SubscriptionPlanModel plan) {
    if (plan.isPopular) {
      return "KHUYÊN DÙNG - PHỔ BIẾN NHẤT";
    }
    if (plan.planId.toLowerCase() == "trial") {
      return "DÙNG THỬ 14 NGÀY";
    }
    if (plan.durationMonths >= 12) {
      return "TIẾT KIỆM NHẤT";
    }
    return "CƠ BẢN";
  }

  Color _getBadgeColor(SubscriptionPlanModel plan) {
    if (plan.isPopular) {
      return const Color(0xFF0284C7);
    }
    return const Color(0xFF0F172A);
  }

  String _getButtonText(SubscriptionPlanModel plan) {
    if (plan.isPopular) {
      return "Đăng Ký Gói Khuyên Dùng";
    }
    if (plan.price == 0) {
      return "Bắt Đầu Dùng Thử";
    }
    return "Đăng Ký Ngay";
  }

  // Checkout
  Future<void> _proceedToCheckout({
    required String planId,
    required String planName,
    required double price,
    required int durationMonths,
  }) async {
    if (price == 0) {
      Get.snackbar(
        "Thành công",
        "Tài khoản của bạn đã được kích hoạt gói dùng thử 14 ngày.",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
      _initSubscriptionFlow();
      return;
    }

    Get.dialog(
      const Center(
        child: CircularProgressIndicator(color: Color(0xFF0284C7)),
      ),
      barrierDismissible: false,
    );

    final checkout = await SubscriptionService.createCheckout(
      planId: planId,
      durationMonths: durationMonths > 0 ? durationMonths : 1,
    );

    Get.back();

    if (checkout != null) {
      String userId = "";
      if (Get.isRegistered<AuthController>()) {
        userId = Get.find<AuthController>().currentUser.value?.id ?? "";
      }
      if (userId.isEmpty && _myStatus != null) {
        userId = _myStatus!.userId;
      }
      if (userId.isEmpty) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        userId = prefs.getString('user_id') ?? prefs.getString('userId') ?? "";
      }

      final result = await Get.to(() => SubscriptionPaymentPage(
            checkoutData: checkout,
            userId: userId,
          ));

      if (result == true) {
        _initSubscriptionFlow();
      }
    } else {
      Get.snackbar(
        "Lỗi thanh toán",
        "Không thể tạo mã thanh toán. Vui lòng thử lại sau!",
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
        margin: const EdgeInsets.all(15),
      );
    }
  }

  void _onSelectPlanFromPricing(SubscriptionPlanModel plan) {
    int duration = plan.durationMonths > 0 ? plan.durationMonths : 1;
    if (plan.planId.toLowerCase() == "trial") duration = 0;

    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: plan.isPopular
                        ? const Color(0xFF0284C7).withOpacity(0.12)
                        : const Color(0xFF2211C2).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    color: plan.isPopular
                        ? const Color(0xFF0284C7)
                        : const Color(0xFF2211C2),
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        plan.price == 0
                            ? "Miễn phí"
                            : "${_formatPrice(plan.price)} ${_formatPeriod(plan.price, plan.durationMonths)}",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: plan.isPopular
                              ? const Color(0xFF0284C7)
                              : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 14),
            Text(
              "Thông tin đơn hàng",
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Gói dịch vụ:",
                          style:
                              TextStyle(color: Colors.black54, fontSize: 13)),
                      Text(plan.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Thời hạn:",
                          style:
                              TextStyle(color: Colors.black54, fontSize: 13)),
                      Text(
                        plan.durationMonths > 0
                            ? "${plan.durationMonths} Tháng"
                            : "14 Ngày dùng thử",
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Hình thức kích hoạt:",
                          style:
                              TextStyle(color: Colors.black54, fontSize: 13)),
                      Text(
                        plan.price == 0
                            ? "Kích hoạt ngay"
                            : "Quét VietQR tự động",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: plan.price == 0
                                ? Colors.green
                                : const Color(0xFF0284C7),
                            fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  Get.back();
                  _proceedToCheckout(
                    planId: plan.planId,
                    planName: plan.name,
                    price: plan.price,
                    durationMonths: duration,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: plan.isPopular
                      ? const Color(0xFF0284C7)
                      : const Color(0xFF0F172A),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: Text(
                  plan.price == 0
                      ? "Bắt Đầu Dùng Thử Ngay"
                      : "Tiến Hành Thanh Toán (${_formatPrice(plan.price)}đ)",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF0F172A), size: 20),
          onPressed: () {
            if (_viewMode == SubscriptionViewMode.pricingTable &&
                _myStatus?.hasActivePlan == true) {
              setState(() {
                _viewMode = SubscriptionViewMode.currentActivePlan;
              });
            } else {
              Get.back();
            }
          },
        ),
        title: Text(
          _viewMode == SubscriptionViewMode.currentActivePlan
              ? "Gói Cước Hiện Tại"
              : "Gói Dịch Vụ EzBiz",
          style: const TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF0F172A)),
            tooltip: "Tải lại",
            onPressed: _initSubscriptionFlow,
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF0284C7)),
              )
            : _viewMode == SubscriptionViewMode.currentActivePlan
                ? _buildActivePlanView()
                : _buildPricingPlansView(),
      ),
    );
  }

  Widget _buildActivePlanView() {
    final plan = _myStatus!.currentPlanDetails!;
    final daysRemaining = _myStatus!.daysRemaining;
    final expiresAt = _formatDate(_myStatus!.expiresAt);
    final isExpiringSoon = daysRemaining <= 7;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withOpacity(0.25),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                        border:
                            Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFF38BDF8),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            "ĐANG SỬ DỤNG",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.workspace_premium_rounded,
                      color: Color(0xFF38BDF8),
                      size: 32,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  plan.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  plan.description,
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(color: Colors.white24),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "HẠN SỬ DỤNG",
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          expiresAt,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isExpiringSoon
                            ? const Color(0xFFDC2626).withOpacity(0.2)
                            : const Color(0xFF0284C7).withOpacity(0.25),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isExpiringSoon
                              ? const Color(0xFFEF4444)
                              : const Color(0xFF38BDF8),
                        ),
                      ),
                      child: Text(
                        "Còn $daysRemaining ngày",
                        style: TextStyle(
                          color: isExpiringSoon
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFBAE6FD),
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),

          const Text(
            "Quyền Lợi Đang Được Sử Dụng",
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: plan.features.length,
              separatorBuilder: (_, __) => const Divider(height: 18),
              itemBuilder: (context, index) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE0F2FE),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        plan.features[index],
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade800,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 30),

          //  Gia hạn gói này
          // SizedBox(
          //   width: double.infinity,
          //   height: 52,
          //   child: ElevatedButton.icon(
          //     onPressed: () {
          //       _proceedToCheckout(
          //         planId: plan.planId,
          //         planName: plan.name,
          //         price: plan.price,
          //         durationMonths:
          //             plan.durationMonths > 0 ? plan.durationMonths : 1,
          //       );
          //     },
          //     icon: const Icon(Icons.autorenew_rounded, color: Colors.white),
          //     label: const Text(
          //       "Gia Hạn Thêm Gói Này",
          //       style: TextStyle(
          //         color: Colors.white,
          //         fontWeight: FontWeight.bold,
          //         fontSize: 16,
          //       ),
          //     ),
          //     style: ElevatedButton.styleFrom(
          //       backgroundColor: const Color(0xFF0284C7),
          //       elevation: 0,
          //       shape: RoundedRectangleBorder(
          //         borderRadius: BorderRadius.circular(16),
          //       ),
          //     ),
          //   ),
          // ),
          // const SizedBox(height: 12),

          // Nâng cấp / Xem các gói khác
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () async {
                setState(() => _isLoading = true);
                await _fetchPricingPlans(switchToPricing: true);
              },
              icon: const Icon(Icons.swap_horiz_rounded,
                  color: Color(0xFF0F172A)),
              label: const Text(
                "Nâng Cấp Gói Cao Hơn / Đổi Gói",
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPricingPlansView() {
    final bool isExpired = _myStatus != null && !_myStatus!.hasActivePlan;

    if (_plans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.layers_clear_outlined,
                size: 60, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              "Chưa có gói dịch vụ nào",
              style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _initSubscriptionFlow,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text("Thử lại"),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            )
          ],
        ),
      );
    }

    return Column(
      children: [
        const SizedBox(height: 8),

        // Cảnh báo nếu gói đã hết hạn
        if (isExpired && _myStatus?.status == 'expired') ...[
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: Color(0xFFDC2626), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Gói dịch vụ của bạn đã hết hạn. Vui lòng đăng ký gói mới để tiếp tục sử dụng!",
                    style: TextStyle(
                      color: Colors.red.shade900,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],

        // Tiêu đề đầu trang
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Text(
                "Nâng Tầm Kinh Doanh Của Bạn",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                "Chọn gói phù hợp để mở khóa toàn bộ sức mạnh quản lý bán hàng & trợ lý AI thuế",
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // PageView dạng thẻ card cuộn ngang fetch từ API
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: _plans.length,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemBuilder: (context, index) {
              final plan = _plans[index];
              final isCurrentTab = _currentPage == index;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: _buildPlanCard(plan, isCurrentTab),
              );
            },
          ),
        ),

        // Chỉ báo chấm chuyển trang (Page Indicator Dots)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_plans.length, (index) {
              final isSelected = _currentPage == index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: isSelected ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF0284C7)
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildPlanCard(SubscriptionPlanModel plan, bool isCurrentTab) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Khung thẻ Card
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isCurrentTab
                  ? const Color(0xFF0284C7)
                  : const Color(0xFFE2E8F0),
              width: isCurrentTab ? 2.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isCurrentTab
                    ? const Color(0xFF0284C7).withOpacity(0.2)
                    : Colors.black.withOpacity(0.04),
                blurRadius: isCurrentTab ? 22 : 10,
                offset: const Offset(0, 8),
              )
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              // Tên gói
              Text(
                plan.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              // Mô tả ngắn
              Text(
                plan.description,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 16),

              // Khung giá nền xám nhạt
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(color: Color(0xFF0F172A)),
                        children: [
                          TextSpan(
                            text: _formatPrice(plan.price),
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          if (plan.price > 0)
                            TextSpan(
                              text:
                                  " ${_formatPeriod(plan.price, plan.durationMonths)}",
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Danh sách các quyền lợi / tính năng
              Expanded(
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: plan.features.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, fIndex) {
                    final feature = plan.features[fIndex];
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Color(0xFFE0F2FE),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: Color(0xFF0284C7),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            feature,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade800,
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              const SizedBox(height: 12),
              // Nút Đăng ký ở chân thẻ Card
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => _onSelectPlanFromPricing(plan),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isCurrentTab
                        ? const Color(0xFF0284C7)
                        : const Color(0xFF0F172A),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    _getButtonText(plan),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Huy hiệu (Badge) nổi trên mép trên của Card
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: _getBadgeColor(plan),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _getBadgeColor(plan).withOpacity(0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (plan.isPopular) ...[
                    const Text(
                      "🔥",
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    _getBadgeText(plan),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
