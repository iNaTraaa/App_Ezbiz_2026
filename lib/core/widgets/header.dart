import 'package:ezbiz/modules/profile/views/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';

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
                            () => Text(
                              authController.currentUser.value?.fullName ??
                                  "Khách",
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                              // Dùng ellipsis nếu tên quá dài vượt quá màn hình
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

            //  Tiêu đề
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

            //  Icon thông báo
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
