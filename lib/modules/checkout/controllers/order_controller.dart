import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:get/get.dart';

// Lớp này dùng để tạo đơn hàng khi thanh toán
// Lưu đơn hàng vào collection 'orders' trên Firestore
class OrderController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Biến này dùng để truyền sang trang bán chạy (Reactive List)
  RxList<OrderModel> orders = <OrderModel>[].obs;

  // Biến quản lý luồng dữ liệu để hủy khi cần
  StreamSubscription? _orderSubscription;

  @override
  void onInit() {
    super.onInit();
    // [LOGIC MỚI] Lắng nghe trạng thái đăng nhập
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        // Nếu đã đăng nhập -> Bắt đầu lấy dữ liệu theo UID của user đó
        _bindOrderStream(user.uid);
      } else {
        // Nếu đăng xuất -> Xóa dữ liệu và hủy luồng
        orders.clear();
        _orderSubscription?.cancel();
      }
    });
  }

  // [ĐÃ SỬA] Hàm nhận vào uid (String) để lấy đúng đơn hàng
  void _bindOrderStream(String uid) {
    // Hủy stream cũ nếu có để tránh rò rỉ bộ nhớ
    _orderSubscription?.cancel();

    // Tạo luồng dữ liệu (Stream)
    Stream<List<OrderModel>> stream = _firestore
        .collection('orders')
        .where('sellerId', isEqualTo: uid) // Chỉ lấy đơn của shop mình
        // .orderBy('createdAt', descending: true) // Bỏ comment nếu muốn sắp xếp
        .snapshots()
        .map((query) {
      List<OrderModel> retVal = [];
      for (var element in query.docs) {
        try {
          retVal.add(OrderModel.fromJson(element.data()));
        } catch (e) {
          print("OrderController: Lỗi parse đơn hàng ${element.id}: $e");
        }
      }
      return retVal;
    });

    // Gắn luồng dữ liệu vào biến 'orders'
    orders.bindStream(stream);
  }

  // -----------------------------------------------------------------------
  // CÁC HÀM XỬ LÝ THANH TOÁN
  // -----------------------------------------------------------------------

  // Tạo đơn hàng mới
  Future<String?> createOrder(OrderModel order) async {
    try {
      String? currentUid = FirebaseAuth.instance.currentUser?.uid;
      print("[OrderController] Creating order for seller: $currentUid");

      Map<String, dynamic> data = order.toJson();

      if (data['sellerId'] == null || data['sellerId'].toString().isEmpty) {
        data['sellerId'] = currentUid;
      }

      DocumentReference docRef =
          await _firestore.collection('orders').add(data);

      print("[OrderController] Order created with ID: ${docRef.id}");
      return docRef.id;
    } catch (e) {
      print("[OrderController] Error creating order: $e");
      return null;
    }
  }

  // [ĐÃ FIX LỖI TRANSACTION] Hàm trừ kho an toàn (Read before Write)
  // Bạn nên dùng hàm này thay cho hàm cũ để tránh lỗi crash app khi thanh toán
  Future<void> decreaseStock(List<CartItem> cartItems) async {
    try {
      await _firestore.runTransaction((transaction) async {
        // BƯỚC 1: Đọc tất cả dữ liệu trước
        List<DocumentSnapshot> snapshots = [];
        List<DocumentReference> refs = [];

        for (var item in cartItems) {
          // Lưu ý: Đảm bảo path collection đúng là 'users -> uid -> inventory' nếu bạn lưu theo user
          // Hoặc 'products' nếu lưu chung. Ở đây tôi dùng logic chung 'products' theo code cũ của bạn
          // Nếu bạn dùng 'users/uid/inventory' hãy sửa lại path nhé.
          DocumentReference docRef =
              _firestore.collection('products').doc(item.product.id);

          DocumentSnapshot snapshot = await transaction.get(docRef);
          snapshots.add(snapshot);
          refs.add(docRef);
        }

        // BƯỚC 2: Ghi dữ liệu sau
        for (int i = 0; i < cartItems.length; i++) {
          var item = cartItems[i];
          var snapshot = snapshots[i];
          var docRef = refs[i];

          if (snapshot.exists) {
            var data = snapshot.data() as Map<String, dynamic>;
            int currentStock = data['stock'] ?? 0;
            int newStock = currentStock - item.quantity;

            // Chống âm kho
            if (newStock < 0) newStock = 0;

            transaction.update(docRef, {
              'stock': newStock,
            });
          }
        }
      });
    } catch (e) {
      print("Lỗi trừ kho: $e");
      throw e;
    }
  }
}
