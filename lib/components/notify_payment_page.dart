import 'package:ezbiz/modules/checkout/views/success_page.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:get/get.dart';

class NotificationService {
  static bool _isListening = false;

  // static Future<void> checkAndInitNotification() async {
  //   try {
  //     // 1. Kiểm tra quyền (Xử lý Null Safety)
  //     final bool? isGranted =
  //         await NotificationListenerService.isPermissionGranted();
  //     final bool status = isGranted ?? false;

  //     if (!status) {
  //       print(" App chưa có quyền. Đang mở cài đặt");
  //       // KHÔNG await để tránh treo luồng và crash 'Reply already submitted'
  //       NotificationListenerService.requestPermission();
  //       return;
  //     }

  //     if (!_isListening) {
  //       _startListening();
  //     }
  //   } catch (e) {
  //     print("checkAndInitNotification: $e");
  //   }
  // }

  static Future<void> checkAndInitNotification() async {
    try {
      // 1. Chỉ dùng await để KIỂM TRA trạng thái (Hàm này an toàn)
      final bool? isGranted =
          await NotificationListenerService.isPermissionGranted();

      if (isGranted == true) {
        print("✅ [SYSTEM] Quyền đã có. Bắt đầu lắng nghe...");
        _startListening();
        return; // Kết thúc hàm nếu đã có quyền
      }

      // 2. Nếu chưa có quyền: Mở cài đặt nhưng TUYỆT ĐỐI KHÔNG DÙNG 'await'
      print("🚀 [DEBUG] Đang mở trang cài đặt hệ thống...");
      NotificationListenerService.requestPermission();

      // Hàm kết thúc tại đây, giải phóng luồng chính để App không bị treo.
    } catch (e) {
      print("❌ [LỖI] checkAndInitNotification: $e");
    }
  }

  static void _startListening() {
    print("Bắt đầu lắng nghe thông báo có mã đơn hàng EZxxxx");
    _isListening = true;

    NotificationListenerService.notificationsStream.listen((event) {
      String? content = event.content; // Bản 0.3.5 dùng .content

      // Kiểm tra nếu nội dung có chứa từ khóa 'EZ'
      if (content != null && content.contains("EZ")) {
        // TRÍCH XUẤT MÃ: Tìm mã có định dạng EZ và 4 chữ số
        RegExp regExp = RegExp(r"EZ\d{4}");
        String? orderCode = regExp.stringMatch(content);

        if (orderCode != null) {
          print("Đã bắt được mã: $orderCode");
          // Truyền orderCode đã tìm thấy vào hàm xử lý
          _handleOrderPayment(orderCode);
        } else {
          print("Tìm thấy từ khóa 'EZ' nhưng không đúng định dạng EZxxxx");
        }
      }
    });
  }

  // Hàm gửi dữ liệu lên Backend
  static void _handleOrderPayment(String orderCode) async {
    print("Mã oder: $orderCode");

    final User? user = FirebaseAuth.instance.currentUser;
    final String? sellerId = user?.uid;

    if (sellerId == null) {
      print("Không tìm thấy sellerId .");
      return;
    }

    print("SellerId: $sellerId. Chuẩn bị gửi http");

    try {
      // Đảm bảo URL Ngrok này trùng khớp với URL đang chạy ở Terminal Ngrok của bạn
      final String url =
          'https://exemplary-unexaggerating-arron.ngrok-free.dev/confirm-payment';
      print("Đang gửi POST tới: $url");

      final response = await http
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'order_code': orderCode.trim(),
              'seller_id': sellerId,
            }),
          )
          .timeout(const Duration(seconds: 10));

      print("Server phản hồi! Status: ${response.statusCode}");
      print("Body: ${response.body}");

      if (response.statusCode == 200) {
        print("Backend xác nhận đơn hàng thành công");
        Get.offAll(const SuccessPage());
      } else {
        print("Backend nhận được nhưng từ chối xử lý.");
      }
    } catch (e) {
      print("Lỗi kết nối Backend: $e");
    }
  }
}
