import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';

// Lớp này dùng để tạo đơn hàng khi thanh toán
// Lưu đơn hàng vào collection 'orders' trên Firestore
class OrderController {
  // Tạo đơn hàng mới
  // Trả về ID của đơn hàng nếu thành công, null nếu thất bại
  Future<String?> createOrder(OrderModel order) async {
    try {
      // Lấy ID người bán từ tài khoản đang đăng nhập
      String? currentUid = FirebaseAuth.instance.currentUser?.uid;
      print("[OrderController] Creating order for seller: $currentUid");

      // Chuyển đơn hàng thành dạng Map để lưu
      Map<String, dynamic> data = order.toJson();

      // Nếu chưa có sellerId thì gán từ tài khoản hiện tại
      if (data['sellerId'] == null || data['sellerId'].toString().isEmpty) {
        data['sellerId'] = currentUid;
      }

      print(
          "[OrderController] Order data: sellerId=${data['sellerId']}, status=${data['status']}, total=${data['totalAmount']}");

      // Thêm đơn hàng vào Firestore và lấy ID
      DocumentReference docRef =
          await FirebaseFirestore.instance.collection('orders').add(data);

      print("[OrderController] Order created with ID: ${docRef.id}");
      return docRef.id;
    } catch (e) {
      // Lỗi xảy ra thì trả về null
      print("[OrderController] Error creating order: $e");
      return null;
    }
  }

  Future<void> decreaseStock(List<CartItem> cartItems) async {
    final firestore = FirebaseFirestore.instance;
    WriteBatch batch = firestore.batch();

    for (var item in cartItems) {
      // Kiểm tra : item.product.id phải trùng với Document ID
      DocumentReference productRef =
          firestore.collection('products').doc(item.product.id);

      // Kiểm tra tên field
      batch.update(productRef, {
        'stock': FieldValue.increment(-item.quantity),
      });
    }
    await batch.commit().then((_) {}).catchError((error) {
      throw error;
    });
  }
}
