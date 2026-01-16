import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PushNotificationService {
  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  static Future<void> saveTokenToFirestore(String sellerId) async {
    // Lấy token của máy này
    String? token = await _fcm.getToken();

    if (token != null) {
      // Lưu vào collection 'sellers' trên Firestore
      await FirebaseFirestore.instance
          .collection('sellers')
          .doc(sellerId)
          .set({'fcm_token': token}, SetOptions(merge: true));
      print("Đã cập nhật Token cho Na Tra: $token");
    }
  }
}