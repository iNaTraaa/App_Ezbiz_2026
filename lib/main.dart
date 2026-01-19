import 'package:ezbiz/core/widgets/notify_payment_service.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/home/views/splash_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Khởi tạo Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Inject AuthController sớm để các trang có thể sử dụng ngay
  Get.put(AuthController());

  //  Kiểm tra quyền sau khi UI đã ổn định hoàn toàn 
  // Việc này giúp tránh xung đột với tiến trình khởi tạo Token của Firebase Messaging
  Future.delayed(const Duration(milliseconds: 1500), () {
    NotificationService.checkAndInitNotification();
  });

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // Đăng ký bộ theo dõi vòng đời ứng dụng để bắt sự kiện quay lại App
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    // Hủy đăng ký khi App bị đóng hoàn toàn để tránh rò rỉ bộ nhớ
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) { 
    if (state == AppLifecycleState.resumed) {
      // Thêm một khoảng nghỉ 1 giây để Android cập nhật xong bảng quyền
      Future.delayed(const Duration(seconds: 1), () async {
        final bool isGranted =
            await NotificationListenerService.isPermissionGranted() ?? false;

        if (isGranted) {
          print("Quyền notify listener đã được kích hoạt thành công!");
          NotificationService.checkAndInitNotification();
        } else {
          print(" Người dùng quay lại nhưng vẫn chưa cấp quyền.");
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'EZ Biz App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2211C2)),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}
