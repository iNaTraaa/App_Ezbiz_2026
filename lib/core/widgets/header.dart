import 'package:ezbiz/modules/profile/views/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/checkout/controllers/payment_queue_controller.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:intl/intl.dart';
import 'dart:math';

class Header extends StatelessWidget {
  final String title;
  final bool showGreeting;
  final VoidCallback? onAvatarTap;
  const Header(
      {super.key,
      required this.title,
      this.showGreeting = false,
      this.onAvatarTap});

  // Lấy hoặc tạo mới AuthController
  AuthController get authController {
    if (Get.isRegistered<AuthController>()) {
      return Get.find<AuthController>();
    } else {
      return Get.put(AuthController());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFFE8F9F1),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              flex: showGreeting ? 5 : 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: onAvatarTap,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Colors.blue, Colors.purple, Colors.red],
                        ),
                      ),
                      child: const CircleAvatar(
                        radius: 20,
                        backgroundImage: AssetImage(
                          'lib/assets/images/logo_eb.png',
                        ),
                      ),
                    ),
                  ),

                  // Chỉ hiện khi ở trang chủ
                  if (showGreeting) ...[
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Chào bạn',
                            style: TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                          Obx(
                            () {
                              final user = authController.currentUser.value;
                              final String name = (user?.fullName != null &&
                                      user!.fullName!.trim().isNotEmpty)
                                  ? user.fullName!
                                  : (user?.email != null &&
                                          user!.email!.trim().isNotEmpty
                                      ? user.email!.split('@')[0]
                                      : "Hộ kinh doanh");
                              return Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                                overflow: TextOverflow.ellipsis,
                                softWrap: false,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Tiêu đề
            Expanded(
              flex: showGreeting ? 1 : 4,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF333333),
                ),
              ),
            ),

            //  Icon thông báo nhận tiền đa luồng chạy nền
            Expanded(
              flex: 1,
              child: Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onTap: () {
                    // Xóa số lượng thông báo chưa đọc khi nhấn mở xem
                    PaymentQueueController.to.unreadNotificationCount.value = 0;
                    _showNotificationsBottomSheet(context);
                  },
                  child: Obx(() {
                    final unread =
                        PaymentQueueController.to.unreadNotificationCount.value;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ShakingBell(unreadCount: unread),
                        // Hiển thị Badge tròn đỏ chứa số lượng thông báo mới chưa đọc
                        if (unread > 0)
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 16,
                                minHeight: 16,
                              ),
                              child: Text(
                                "$unread",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Hàm hiển thị danh sách lịch sử nhận tiền thành công của các đơn hàng trong hàng đợi
  void _showNotificationsBottomSheet(BuildContext context) {
    Get.bottomSheet(
      Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.6,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Thông Báo Nhận Tiền",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Get.back(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Flexible(
              child: Obx(() {
                final list = PaymentQueueController.to.completedNotifications;
                if (list.isEmpty) {
                  return const SizedBox(
                    height: 150,
                    child: Center(
                      child: Text(
                        "Chưa có thông báo nhận tiền mới nào.",
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final order = list[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      color: Colors.green.shade50,
                      elevation: 0.5,
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.green,
                          child: Icon(Icons.check, color: Colors.white),
                        ),
                        title: Text(
                          "Đơn hàng ${order.orderCode} thành công",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            "Đã nhận: ${NumberFormat.currency(locale: 'vi_VN', symbol: '₫').format(order.totalAmount)}\nThời gian: ${DateFormat('HH:mm dd/MM').format(order.createdAt)}",
                            style: const TextStyle(
                                fontSize: 12, color: Colors.black87),
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }
}

// Widget Chuông thông báo
class ShakingBell extends StatefulWidget {
  final int unreadCount;
  const ShakingBell({super.key, required this.unreadCount});

  @override
  State<ShakingBell> createState() => _ShakingBellState();
}

class _ShakingBellState extends State<ShakingBell>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // Khởi tạo controller thời gian
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );

    // Nếu lúc khởi tạo đã có thông báo chưa đọc thì kích hoạt animation chu kỳ 5s
    if (widget.unreadCount > 0) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant ShakingBell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Nếu có tin nhắn chưa đọc và chưa lắc -> Bắt đầu lặp chu kỳ 5 giây
    if (widget.unreadCount > 0) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      // Khi đã được đọc (unreadCount == 0) -> Dừng lắc và đưa chuông về vị trí cân bằng
      _controller.stop();
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        double rotation = 0.0;
        if (_controller.isAnimating) {
          // Chỉ lắc trong 1 giây đầu tiên của chu kỳ 5 giây (khi giá trị controller < 0.2)
          if (_controller.value < 0.2) {
            double t = _controller.value /
                0.2; // Chuẩn hóa thời gian lắc từ 0.0 đến 1.0 trong 1 giây đầu
            rotation =
                sin(t * 6 * pi) * 0.25 * (1.0 - t); // Hiệu ứng lắc tắt dần
          }
        }
        return Transform.rotate(
          angle: rotation,
          alignment: Alignment.topCenter,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Color(0xFFDDE0FF),
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.unreadCount > 0
                  ? Icons
                      .notifications_active_outlined // Chuông có chấm rung khi có tin
                  : Icons.notifications_none_outlined, // Chuông tĩnh khi trống
              color: const Color(0xFF2D3243),
              size: 24,
            ),
          ),
        );
      },
    );
  }
}
