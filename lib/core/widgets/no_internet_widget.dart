import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:ezbiz/core/services/network_controller.dart';

class NoInternetWidget extends StatelessWidget {
  final VoidCallback? onRetry;
  final String title;
  final String description;
  final String svgPath;
  final double imageHeight;

  const NoInternetWidget({
    super.key,
    this.onRetry,
    this.title = 'Không có kết nối Internet',
    this.description =
        'Vui lòng kiểm tra lại đường truyền Wi-Fi hoặc dữ liệu di động (3G/4G/5G) trên thiết bị của bạn.',
    this.svgPath = 'lib/assets/images/no_internet_connection.svg',
    this.imageHeight = 200,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SvgPicture.asset(
              svgPath,
              height: imageHeight,
              fit: BoxFit.contain,
              placeholderBuilder: (context) => SizedBox(
                height: imageHeight,
                child: const Center(
                  child: Icon(
                    Icons.wifi_off_rounded,
                    size: 80,
                    color: Color(0xFFE53935),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            // Tiêu đề
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 12),
            // Mô tả
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 28),
            // Nút Thử lại
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () async {
                  if (onRetry != null) {
                    onRetry!();
                  } else if (Get.isRegistered<NetworkController>()) {
                    await Get.find<NetworkController>().checkNetworkManual();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2211C2),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.refresh_rounded, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Thử lại',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Nút Cài đặt mạng
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: () {
                  if (Get.isRegistered<NetworkController>()) {
                    Get.find<NetworkController>().openNetworkSettings();
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF334155),
                  side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.settings_outlined, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Cài đặt mạng',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

