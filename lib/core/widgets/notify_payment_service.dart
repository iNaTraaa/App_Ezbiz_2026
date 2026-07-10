import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/checkout/views/success_page.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:get/get.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Lớp này dùng để lắng nghe thông báo thanh toán
class NotificationService {
  static bool _isListening = false;

  // Lưu danh sách mã đã bắt được để không gửi POST trùng lên Backend
  static final Set<String> _processedCodes = {};
  // Biến khóa để chặn việc chuyển trang (offAll) nhiều lần gây chớp màn hình
  static bool _isNavigating = false;

  static Future<bool> isPermissionGranted() async {
    try {
      return await NotificationListenerService.isPermissionGranted() ?? false;
    } catch (e) {
      print("isPermissionGranted error: $e");
      return false;
    }
  }

  static Future<void> checkAndInitNotification({bool requestIfNotGranted = true}) async {
    try {
      final bool? isGranted =
          await NotificationListenerService.isPermissionGranted();

      if (isGranted == true) {
        print("Quyền đã có. Bắt đầu lắng nghe...");
        _startListening();
        return;
      }

      if (requestIfNotGranted) {
        print(" Đang mở trang cài đặt hệ thống");
        NotificationListenerService.requestPermission();
      } else {
        print("Quyền lắng nghe thông báo chưa được cấp, bỏ qua yêu cầu tự động khi khởi chạy app.");
      }
    } catch (e) {
      print("checkAndInitNotification: $e");
    }
  }

  static void _startListening() {
    print("Lắng nghe thông báo có mã đơn hàng EZxxxx");
    _isListening = true;

    NotificationListenerService.notificationsStream.listen((event) {
      String? content = event.content;

      if (content != null && content.contains("EZ")) {
        RegExp regExp = RegExp(r"EZ\d{4}");
        String? orderCode = regExp.stringMatch(content);

        if (orderCode != null) {
          // KIỂM TRA: Nếu mã này đang xử lý rồi thì bỏ qua luôn, không gọi Backend
          if (_processedCodes.contains(orderCode)) {
            print(
                "Mã $orderCode đã được xử lý hoặc đang trong tiến trình, bỏ qua.");
            return;
          }

          print("Đã bắt được mã mới: $orderCode");
          _handleOrderPayment(orderCode);
        }
      }
    });
  }

  static void _handleOrderPayment(String orderCode) async {
    // Đánh dấu mã này đang được xử lý ngay lập tức
    _processedCodes.add(orderCode);

    final User? user = FirebaseAuth.instance.currentUser;
    final String? sellerId = user?.uid;

    if (sellerId == null) {
      print("Không tìm thấy sellerId.");
      _processedCodes.remove(orderCode); // Giải phóng mã nếu lỗi logic
      return;
    }

    try {
      final String baseUrl = dotenv.env['baseUrl'] ?? '';
      final String url = '$baseUrl/confirm-payment';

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

      // Phân tích kết quả từ Backend
      final Map<String, dynamic> result = jsonDecode(response.body);
      final String status = result['status'] ?? '';

      // Chấp nhận cả trường hợp 'success' (mới) và 'already_confirmed' (đã xong trước đó)
      if (response.statusCode == 200 &&
          (status == 'success' || status == 'already_confirmed')) {
        // CHỐT CHẶN ĐIỀU HƯỚNG: Chỉ chuyển trang nếu chưa có luồng nào đang chuyển
        if (!_isNavigating) {
          _isNavigating = true;
          print(
              "Backend xác nhận đơn hàng thành công. Tiến hành chuyển trang.");

          OrderModel? completedOrder =
              await _getOrderByCode(orderCode, sellerId);

          // Chuyển trang duy nhất 1 lần
          Get.offAll(() => SuccessPage(order: completedOrder));

          // Sau 3 giây reset lại khóa để có thể nhận đơn hàng tiếp theo (mã khác)
          Future.delayed(const Duration(seconds: 3), () {
            _isNavigating = false;
          });
        }
      } else {
        print("Backend từ chối hoặc lỗi: ${response.body}");
        // Nếu Backend báo lỗi (không phải do trùng), cho phép thử lại mã này nếu thông báo bắn lại
        _processedCodes.remove(orderCode);
      }
    } catch (e) {
      print("Lỗi kết nối Backend: $e");
      _processedCodes.remove(orderCode); // Cho phép thử lại khi có mạng
    }
  }

  static Future<OrderModel?> _getOrderByCode(
      String orderCode, String sellerId) async {
    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where('orderCode', isEqualTo: orderCode)
          .where('sellerId', isEqualTo: sellerId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        return OrderModel.fromJson(doc.data(), docId: doc.id);
      }
    } catch (e) {
      print("Lỗi lấy thông tin đơn hàng: $e");
    }
    return null;
  }
}
