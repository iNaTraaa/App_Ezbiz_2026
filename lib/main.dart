import 'package:http/http.dart' as http;
import 'package:ezbiz/core/services/app_http_client.dart';
import 'package:ezbiz/core/widgets/notify_payment_service.dart';
import 'package:ezbiz/core/services/network_controller.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';
import 'package:ezbiz/modules/history_order/controller/order_history_controller.dart';
import 'package:ezbiz/modules/home/views/splash_screen.dart';
import 'package:ezbiz/modules/warehouse/controllers/product_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:ezbiz/modules/checkout/controllers/payment_queue_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load file .env
  await dotenv.load(fileName: ".env");

  // Khởi tạo Firebase
  // await Firebase.initializeApp(
  //   options: DefaultFirebaseOptions.currentPlatform,
  // );

  // Đăng kí các controller dùng chung cho app
  Get.put(AuthController(), permanent: true);
  Get.put(ProductController(),
      permanent: true); // Permanent: true để GetX không tự ý xóa Controller
  Get.put(OrderHistoryController(),
      permanent: true); // Permanent: true để GetX không tự ý xóa Controller
  Get.put(PaymentQueueController(),
      permanent: true); // Khởi tạo controller hàng đợi thanh toán dưới nền
  Get.put(NetworkController(),
      permanent: true); // Khởi tạo controller theo dõi kết nối mạng toàn cục
  Future.delayed(const Duration(milliseconds: 1500), () {
    NotificationService.checkAndInitNotification(requestIfNotGranted: false);
  });

  http.runWithClient(
    () => runApp(const MyApp()),
    () => AppHttpClient(),
  );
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
      // Kiểm tra trạng thái tài khoản khi người dùng quay lại ứng dụng
      if (Get.isRegistered<AuthController>()) {
        Get.find<AuthController>().checkLoginStatus();
      }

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
