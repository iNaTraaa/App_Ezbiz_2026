import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:app_settings/app_settings.dart';
import 'package:ezbiz/core/views/no_internet_page.dart';

class NetworkController extends GetxController {
  static NetworkController get to {
    if (!Get.isRegistered<NetworkController>()) {
      return Get.put(NetworkController(), permanent: true);
    }
    return Get.find<NetworkController>();
  }

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<dynamic>? _connectivitySubscription;

  final RxBool isOffline = false.obs;
  bool _isFirstCheck = true;
  bool isSplashFinished = false;

  @override
  void onInit() {
    super.onInit();
    _initConnectivity();
    _connectivitySubscription =
        _connectivity.onConnectivityChanged.listen(_updateConnectionStatus);
  }

  // Kích hoạt hiển thị thông báo sau khi SplashScreen kết thúc
  void enableAfterSplash() {
    isSplashFinished = true;
    if (isOffline.value) {
      _showOfflineSnackbar();
    }
  }

  void checkAndRun(VoidCallback action, {String? pageTitle}) {
    if (isOffline.value) {
      Get.to(() => NoInternetPage(title: pageTitle ?? 'Mất kết nối Internet'));
    } else {
      action();
    }
  }

  Future<void> checkNetworkManual() async {
    await _initConnectivity();
  }

  Future<void> _initConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      _updateConnectionStatus(result);
    } catch (e) {
      debugPrint('Lỗi kiểm tra kết nối mạng: $e');
    }
  }

  void _updateConnectionStatus(dynamic status) {
    bool disconnected = false;

    if (status is List<ConnectivityResult>) {
      disconnected = status.contains(ConnectivityResult.none) || status.isEmpty;
    } else if (status is ConnectivityResult) {
      disconnected = status == ConnectivityResult.none;
    }

    if (disconnected) {
      if (!isOffline.value || _isFirstCheck) {
        isOffline.value = true;
        _isFirstCheck = false;
        _showOfflineSnackbar();
      }
    } else {
      if (isOffline.value) {
        isOffline.value = false;
        _closeOfflineSnackbar();
        _showOnlineSnackbar();
      }
      _isFirstCheck = false;
    }
  }

  void _showOfflineSnackbar() {
    if (!isSplashFinished) return; // Không hiển thị khi đang ở SplashScreen

    _closeOfflineSnackbar();

    Get.rawSnackbar(
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.only(bottom: 75, left: 14, right: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: 12,
      backgroundColor: const Color(0xFF2C2C2C),
      duration: null, // Giữ nguyên đến khi có mạng trở lại
      isDismissible: false,
      messageText: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: Color(0x33E53935),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              color: Color(0xFFFF4D4D),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Mất kết nối internet',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Container(
            height: 20,
            width: 1,
            color: Colors.white24,
            margin: const EdgeInsets.symmetric(horizontal: 10),
          ),
          InkWell(
            onTap: openNetworkSettings,
            borderRadius: BorderRadius.circular(6),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                'Cài đặt',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _closeOfflineSnackbar() {
    if (Get.isSnackbarOpen) {
      Get.closeCurrentSnackbar();
    }
  }

  void _showOnlineSnackbar() {
    if (!isSplashFinished) return; 

    _closeOfflineSnackbar();

    Get.rawSnackbar(
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.only(bottom: 75, left: 14, right: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 12,
      backgroundColor: const Color(0xFF1B5E20),
      duration: const Duration(seconds: 3),
      messageText: const Row(
        children: [
          Icon(
            Icons.wifi_rounded,
            color: Colors.white,
            size: 20,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Đã kết nối lại Internet!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> openNetworkSettings() async {
    try {
      await AppSettings.openAppSettings(type: AppSettingsType.wifi);
    } catch (e) {
      try {
        await AppSettings.openAppSettings(type: AppSettingsType.wireless);
      } catch (_) {
        await AppSettings.openAppSettings();
      }
    }
  }

  @override
  void onClose() {
    _connectivitySubscription?.cancel();
    super.onClose();
  }
}
