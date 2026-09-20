import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ezbiz/core/widgets/no_internet_widget.dart';
import 'package:ezbiz/core/services/network_controller.dart';

class NoInternetPage extends StatelessWidget {
  final VoidCallback? onRetry;
  final Widget Function()? targetPageBuilder;
  final VoidCallback? onSuccessRetry;
  final String title;

  const NoInternetPage({
    super.key,
    this.onRetry,
    this.targetPageBuilder,
    this.onSuccessRetry,
    this.title = 'Mất kết nối Internet',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF1E293B),
            size: 20,
          ),
          onPressed: () => Get.back(),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: NoInternetWidget(
          onRetry: () async {
            if (onRetry != null) {
              onRetry!();
              return;
            }
            if (Get.isRegistered<NetworkController>()) {
              await Get.find<NetworkController>().checkNetworkManual();
              if (!Get.find<NetworkController>().isOffline.value) {
                if (targetPageBuilder != null) {
                  // Mở thẳng trang tính năng mục tiêu nếu đã kết nối mạng lại
                  Get.off(targetPageBuilder!);
                } else if (onSuccessRetry != null) {
                  Get.back();
                  onSuccessRetry!();
                } else {
                  Get.back();
                }
              }
            }
          },
        ),
      ),
    );
  }
}
