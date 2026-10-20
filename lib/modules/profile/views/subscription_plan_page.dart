import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/profile/models/subscription_checkout_model.dart';
import 'package:ezbiz/modules/profile/views/subscription_payment_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:ezbiz/modules/profile/models/subscription_plan_model.dart';
import 'package:ezbiz/modules/profile/services/subscription_service.dart';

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
  List<SubscriptionPlanModel> _plans = [];

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    setState(() => _isLoading = true);
    final data = await SubscriptionService.fetchPlans();
    if (mounted) {
      setState(() {
        _plans = data;
        _isLoading = false;
        _currentPage = 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pageController.hasClients) {
            _pageController.jumpToPage(0);
          }
        });
      });
    }
  }

  String _formatPrice(double price) {
    if (price == 0) return "Miễn phí";
    final formatter = NumberFormat("#,###", "vi_VN");
    return formatter.format(price).replaceAll(",", ".");
  }

  String _formatPeriod(SubscriptionPlanModel plan) {
    if (plan.price == 0) {
      return plan.durationMonths > 0
          ? "/ ${plan.durationMonths} Tháng"
          : "14 Ngày";
    }
    if (plan.durationMonths >= 12) {
      return "đ / Năm";
    }
    return "đ / Tháng";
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

  void _onSelectPlan(SubscriptionPlanModel plan) {
    int duration = plan.durationMonths > 0 ? plan.durationMonths : 1;
    if (plan.planId.toLowerCase() == "trial") duration = 0;

    Get.bottomSheet(
      StatefulBuilder(
        builder: (context, setSheetState) {
          bool isSubmitting = false;

          return Container(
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
                                : "${_formatPrice(plan.price)} ${_formatPeriod(plan)}",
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
                              style: TextStyle(color: Colors.black54, fontSize: 13)),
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
                              style: TextStyle(color: Colors.black54, fontSize: 13)),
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
                              style: TextStyle(color: Colors.black54, fontSize: 13)),
                          Text(
                            plan.price == 0
                                ? "Kích hoạt ngay"
                                : "Quét VietQR tự động",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: plan.price == 0 ? Colors.green : const Color(0xFF0284C7),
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
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (plan.price == 0) {
                              // Gói dùng thử
                              Get.back();
                              Get.snackbar(
                                "Thành công",
                                "Tài khoản của bạn đã được kích hoạt gói dùng thử 14 ngày.",
                                backgroundColor: Colors.green,
                                colorText: Colors.white,
                                margin: const EdgeInsets.all(15),
                              );
                              return;
                            }

                            setSheetState(() => isSubmitting = true);
                            Get.dialog(
                              const Center(
                                child: CircularProgressIndicator(color: Color(0xFF0284C7)),
                              ),
                              barrierDismissible: false,
                            );

                            final checkout = await SubscriptionService.createCheckout(
                              planId: plan.planId,
                              durationMonths: duration,
                            );

                            Get.back(); // Đóng loading dialog

                            if (checkout != null) {
                              Get.back(); // Đóng bottom sheet

                              // Lấy userId hiện tại từ AuthController hoặc SharedPreferences
                              String userId = "";
                              if (Get.isRegistered<AuthController>()) {
                                userId = Get.find<AuthController>().currentUser.value?.id ?? "";
                              }
                              if (userId.isEmpty) {
                                SharedPreferences prefs = await SharedPreferences.getInstance();
                                userId = prefs.getString('user_id') ?? prefs.getString('userId') ?? "";
                              }
                              if (userId.isEmpty) {
                                final status = await SubscriptionService.fetchMyStatus();
                                if (status != null) {
                                  userId = status.userId;
                                }
                              }

                              // Mở màn hình thanh toán VietQR và lắng nghe WebSocket
                              final result = await Get.to(() => SubscriptionPaymentPage(
                                checkoutData: checkout,
                                userId: userId,
                              ));

                              if (result == true) {
                                // Tải lại thông tin sau khi thanh toán thành công
                                _loadPlans();
                              }
                            } else {
                              setSheetState(() => isSubmitting = false);
                              Get.snackbar(
                                "Lỗi thanh toán",
                                "Không thể tạo mã thanh toán. Vui lòng thử lại sau!",
                                backgroundColor: Colors.redAccent,
                                colorText: Colors.white,
                                margin: const EdgeInsets.all(15),
                              );
                            }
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
          );
        },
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
          onPressed: () => Get.back(),
        ),
        title: const Text(
          "Gói Dịch Vụ EzBiz",
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF0F172A)),
            tooltip: "Tải lại",
            onPressed: _loadPlans,
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF0284C7)),
              )
            : _plans.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.layers_clear_outlined,
                            size: 60, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          "Chưa có gói dịch vụ nào",
                          style: TextStyle(
                              fontSize: 16, color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _loadPlans,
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
                  )
                : Column(
                    children: [
                      const SizedBox(height: 8),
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
                      const SizedBox(height: 20),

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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 8),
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
                  ),
      ),
    );
  }

  Widget _buildPlanCard(SubscriptionPlanModel plan, bool isCurrentTab) {
    final bool isReco = plan.isPopular;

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
                              text: " ${_formatPeriod(plan)}",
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
                  onPressed: () => _onSelectPlan(plan),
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
