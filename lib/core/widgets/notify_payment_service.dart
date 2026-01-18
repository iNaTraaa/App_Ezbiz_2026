import 'package:ezbiz/modules/checkout/views/success_page.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:get/get.dart';

// Lớp này dùng để lắng nghe thông báo thanh toán
// Khi nhận thông báo có mã EZxxxx sẽ tự động xác nhận đơn hàng
class NotificationService {
  // Biến kiểm tra xem đã đang lắng nghe hay chưa
  static bool _isListening = false;

  // Kiểm tra quyền và bắt đầu lắng nghe thông báo
  // Nếu chưa có quyền sẽ mở cài đặt hệ thống
  static Future<void> checkAndInitNotification() async {
    try {
      // Kiểm tra xem app đã có quyền đọc thông báo chưa
      final bool? isGranted =
          await NotificationListenerService.isPermissionGranted();

      if (isGranted == true) {
        print("✅ [SYSTEM] Quyền đã có. Bắt đầu lắng nghe...");
        _startListening();
        return;
      }

      // Nếu chưa có quyền thì mở trang cài đặt
      // Không dùng await để tránh app bị treo
      print(" Đang mở trang cài đặt hệ thống");
      NotificationListenerService.requestPermission();
    } catch (e) {
      print("checkAndInitNotification: $e");
    }
  }

  // Bắt đầu lắng nghe stream thông báo
  // Tìm thông báo có chứa mã đơn hàng dạng EZxxxx
  static void _startListening() {
    print("Lắng nghe thông báo có mã đơn hàng EZxxxx");
    _isListening = true;

    // Lắng nghe stream thông báo từ hệ thống
    NotificationListenerService.notificationsStream.listen((event) {
      String? content = event.content;

      // Kiểm tra thông báo có chứa "EZ" không
      if (content != null && content.contains("EZ")) {
        // Dùng Regex tìm mã có dạng EZ + 4 số
        RegExp regExp = RegExp(r"EZ\d{4}");
        String? orderCode = regExp.stringMatch(content);

        if (orderCode != null) {
          print("Đã bắt được mã: $orderCode");
          _handleOrderPayment(orderCode);
        } else {
          print("Tìm thấy từ khóa 'EZ' nhưng không đúng định dạng EZxxxx");
        }
      }
    });
  }

  // Gửi mã đơn hàng lên Backend để xác nhận thanh toán
  static void _handleOrderPayment(String orderCode) async {
    print("Mã oder: $orderCode");

    // Lấy ID người bán từ tài khoản đăng nhập
    final User? user = FirebaseAuth.instance.currentUser;
    final String? sellerId = user?.uid;

    if (sellerId == null) {
      print("Không tìm thấy sellerId.");
      return;
    }

    print("SellerId: $sellerId. Chuẩn bị gửi http");

    try {
      // URL API Backend để xác nhận thanh toán
      final String url =
          'https://exemplary-unexaggerating-arron.ngrok-free.dev/confirm-payment';
      print("Đang gửi POST tới: $url");

      // Gửi request POST với mã đơn hàng và ID người bán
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

      // Nếu thành công thì chuyển sang trang Success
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
