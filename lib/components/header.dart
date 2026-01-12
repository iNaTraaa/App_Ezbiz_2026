import 'package:ezbiz/modules/home/views/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';

class Header extends StatelessWidget {
  final String title;
  final bool showGreeting;

  const Header({super.key, required this.title, this.showGreeting = false});

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFFE8F9F1),
      child: SafeArea(
        child: Row(
          children: [
            // --- CỘT TRÁI: Chứa Avatar + Lời chào ---
            // Nếu hiện lời chào (Trang chủ), ta cho flex lớn (vd: 5) để không bị mất tên.
            // Nếu ẩn lời chào, ta cho flex nhỏ (vd: 1) để Tiêu đề có thể căn giữa.
            Expanded(
              flex: showGreeting ? 5 : 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => Get.to(() => const ProfilePage()),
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

                  // CHỈ HIỆN KHI Ở TRANG CHỦ (showGreeting = true)
                  if (showGreeting) ...[
                    const SizedBox(width: 10),
                    Flexible(
                      // Flexible giúp nội dung tên có thể kéo dài tối đa phần flex cho phép
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Chào bạn',
                            style: TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                          Obx(
                            () => Text(
                              authController.currentUser.value?.fullName ??
                                  "Khách",
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                              // Chỉ dùng ellipsis nếu tên quá dài vượt quá màn hình
                              overflow: TextOverflow.visible,
                              softWrap: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // --- CỘT GIỮA: Tiêu đề ---
            // Ở trang chủ (title rỗng), ta cho flex nhỏ để cột trái được rộng.
            // Ở các trang khác, ta cho flex lớn để tiêu đề nổi bật ở giữa.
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

            // --- CỘT PHẢI: Icon thông báo ---
            // Giữ flex bằng 1 để cân bằng với cột trái khi tiêu đề ở giữa.
            Expanded(
              flex: 1,
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFDDE0FF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_none_outlined,
                    color: Color(0xFF2D3243),
                    size: 24,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
