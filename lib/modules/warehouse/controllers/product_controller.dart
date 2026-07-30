import 'dart:async'; // Nhớ thêm import này để dùng StreamSubscription
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:get/get.dart';

// Lớp dùng để quản lý sản phẩm trong kho
// Bao gồm: thêm, sửa, xóa, lọc sản phẩm và xử lý nhập/xuất kho
class ProductController extends GetxController {
  // Đối tượng Firestore để truy cập database
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Đối tượng Firebase Auth để lấy thông tin người dùng hiện tại
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Biến dùng để lưu danh sách sản phẩm realtime
  // Giúp truyền dữ liệu sang trang "Bán chạy nhất" mà không bị lỗi
  RxList<Product> productList = <Product>[].obs;
  var isLoading = true.obs;

  // Quản lý subscription để tránh rò rỉ bộ nhớ
  StreamSubscription? _productSubscription;

  @override
  void onInit() {
    super.onInit();
    // Lắng nghe trạng thái đăng nhập để tự động load dữ liệu
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        // Có user -> bắt đầu bind stream theo UID đó
        _bindProductStream(user.uid);
      } else {
        // Logout -> Xóa dữ liệu và hủy stream
        productList.clear();
        isLoading.value = true;
        _productSubscription?.cancel();
      }
    });
  }

  // Hàm bind stream
  void _bindProductStream(String uid) {
    _productSubscription?.cancel(); // Hủy cái cũ nếu có
    isLoading.value = true;

    _productSubscription = getAllProductsStream(uid).listen((data) {
      productList.assignAll(data);
      isLoading.value = false;
    }, onError: (e) {
      isLoading.value = false;
      print("Lỗi tải sản phẩm: $e");
    });
  }

  // Hàm lấy luồng dữ liệu  (nhận uid từ bên ngoài)
  Stream<List<Product>> getAllProductsStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('inventory')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Product.fromMap(doc.data(), doc.id);
      }).toList();
    });
  }

  // Lấy collection "inventory" của riêng từng người dùng
  CollectionReference get _productCollection {
    final User? user = _auth.currentUser;
    if (user == null) {
      throw Exception("Người dùng chưa đăng nhập!");
    }
    return _db.collection('users').doc(user.uid).collection('inventory');
  }

  // Thêm sản phẩm mới vào kho
  Future<void> addProduct(Product product) async {
    final User? user = _auth.currentUser;
    if (user == null) return;

    DocumentReference productDoc =
        _db.collection('users').doc(user.uid).collection('inventory').doc();

    WriteBatch batch = _db.batch();

    product.id = productDoc.id;
    batch.set(productDoc, product.toMap());

    if (product.stock > 0) {
      DocumentReference transDoc = _db
          .collection('users')
          .doc(user.uid)
          .collection('transactions')
          .doc();

      batch.set(transDoc, {
        'productId': productDoc.id,
        'productName': product.name,
        'type': 'import',
        'quantity': product.stock,
        'stockAfter': product.stock,
        'priceAtTime': product.price,
        'totalValue': product.stock * product.price,
        'timestamp': FieldValue.serverTimestamp(),
        'note': 'Nhập kho ban đầu khi thêm sản phẩm mới',
      });
    }

    await batch.commit();
  }

  // Lấy danh sách tất cả sản phẩm
  Stream<List<Product>> get products {
    final User? user = _auth.currentUser;
    if (user == null) return Stream.value([]);
    return getAllProductsStream(user.uid);
  }

  // Cập nhật thông tin sản phẩm
  Future<void> updateProduct(Product product) async {
    try {
      await _productCollection.doc(product.id).update(product.toMap());
    } catch (e) {
      print("Lỗi khi cập nhật sản phẩm: $e");
      rethrow;
    }
  }

  // Xóa sản phẩm khỏi kho
  Future<void> deleteProduct(String id) async {
    try {
      await _productCollection.doc(id).delete();
    } catch (e) {
      print("Lỗi khi xóa sản phẩm: $e");
      rethrow;
    }
  }

  // Lấy danh sách sản phẩm theo nhà cung cấp
  Stream<List<Product>> getProductsBySupplier(String supplierName) {
    final User? user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    return _db
        .collection('users')
        .doc(user.uid)
        .collection('inventory')
        .where('provider', isEqualTo: supplierName)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => Product.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  // Lấy danh sách tên các danh mục
  Stream<List<String>> getCategoryNames() {
    final User? user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    return _db
        .collection('users')
        .doc(user.uid)
        .collection('inventory')
        .snapshots()
        .map((snapshot) {
      final categories = snapshot.docs
          .map((doc) => doc.data()['category'] as String? ?? '')
          .where((cat) => cat.isNotEmpty)
          .toSet()
          .toList();

      categories.sort();
      return categories;
    });
  }

  // Nhập thêm số lượng vào sản phẩm đã có
  Future<void> restockProduct(String productId, int addedQuantity) async {
    try {
      DocumentSnapshot doc = await _productCollection.doc(productId).get();

      if (doc.exists) {
        int currentStock = (doc.data() as Map<String, dynamic>)['stock'] ?? 0;
        await _productCollection.doc(productId).update({
          'stock': currentStock + addedQuantity,
        });
      }
    } catch (e) {
      print("Lỗi khi nhập kho: $e");
      rethrow;
    }
  }

  // Lấy danh sách sản phẩm theo danh mục
  Stream<List<Product>> getProductsByCategory(String categoryName) {
    final User? user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    return _db
        .collection('users')
        .doc(user.uid)
        .collection('inventory')
        .where('category', isEqualTo: categoryName)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => Product.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  // Lọc sản phẩm theo danh mục (cho List ngang)
  Stream<List<Product>> getFilteredProducts(String category) {
    final User? user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    var query = _db.collection('users').doc(user.uid).collection('inventory');

    if (category == "Phân loại") {
      return query.snapshots().map((snapshot) {
        return snapshot.docs
            .map((doc) => Product.fromMap(doc.data(), doc.id))
            .toList();
      });
    }

    return query
        .where('category', isEqualTo: category)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => Product.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  // Tìm sản phẩm theo mã SKU
  Future<Product?> getProductBySKU(String sku) async {
    print("---------- DEBUG DATABASE ----------");
    print("SKU nhận từ Camera: '$sku'");

    try {
      var snapshot = await _productCollection
          .where('sku', isEqualTo: sku.trim())
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        var data = snapshot.docs.first.data() as Map<String, dynamic>;
        return Product.fromMap(data, snapshot.docs.first.id);
      } else {
        print(">>> KHÔNG TÌM THẤY SKU NÀY TRONG KHO.");
      }
      return null;
    } catch (e) {
      print("LỖI TRUY VẤN SKU: $e");
      return null;
    }
  }

  // Cập nhật số lượng tồn kho sau khi bán hàng
  Future<void> decreaseStockAfterPayment(List<CartItem> cartItems) async {
    try {
      await _db.runTransaction((transaction) async {
        // Đọc dữ liêụ
        List<DocumentSnapshot> snapshots = [];
        List<DocumentReference> refs = [];

        for (var item in cartItems) {
          DocumentReference docRef = _productCollection.doc(item.product.id);
          // Đọc dữ liệu từ server
          DocumentSnapshot snapshot = await transaction.get(docRef);

          snapshots.add(snapshot);
          refs.add(docRef);
        }

        // Ghi dữ liệu
        for (int i = 0; i < cartItems.length; i++) {
          var item = cartItems[i];
          var snapshot = snapshots[i];
          var docRef = refs[i];

          if (snapshot.exists) {
            var data = snapshot.data() as Map<String, dynamic>;
            int currentStock = data['stock'] ?? 0;

            // Tính toán số lượng mới
            int newStock = currentStock - item.quantity;

            // Chống âm kho
            if (newStock < 0) newStock = 0;

            // Thực hiện lệnh ghi
            transaction.update(docRef, {'stock': newStock});
          }
        }
      });
      print("Đã trừ kho thành công cho toàn bộ sản phẩm trong đơn hàng.");
    } catch (e) {
      print("Lỗi hệ thống khi trừ kho: $e");
      rethrow;
    }
  }

  // Kiểm tra SKU đã tồn tại chưa (trừ sản phẩm đang sửa)
  Future<bool> isSkuUnique(String sku, {String? excludeProductId}) async {
    final snapshot =
        await _productCollection.where('sku', isEqualTo: sku.trim()).get();
    if (snapshot.docs.isEmpty) return true;
    if (excludeProductId != null) {
      // Cho phép trùng với chính mình khi sửa
      return snapshot.docs.every((doc) => doc.id == excludeProductId);
    }
    return false;
  }

  // Lấy tên sản phẩm theo id (public, dùng cho thống kê)
  Future<String?> getProductNameById(String id) async {
    try {
      final doc = await _productCollection.doc(id).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        return data['name'] as String?;
      }
    } catch (_) {}
    return null;
  }

  // Tạo nhanh sản phẩm nếu không tìm thấy trong kho
  Future<Product> createQuickProduct(
      {required String name,
      required String supplierName,
      required String sku,
      required double price}) async {
    final docRef = _productCollection.doc();
    Product newProduct = Product(
      id: docRef.id,
      name: name,
      sku: sku.isNotEmpty ? sku : (name.length < 15 ? name.toUpperCase() : ""),
      category: 'Chưa phân loại',
      price: price,
      stock: 0,
      provider: supplierName,
      description: 'Tạo tự động từ AI/Excel',
    );
    await docRef.set(newProduct.toMap());
    return newProduct;
  }

  // Hoàn lại số lượng tồn kho khi hủy đơn hàng
  Future<void> increaseStockAfterCancellation(List<CartItem> cartItems) async {
    try {
      await _db.runTransaction((transaction) async {
        List<DocumentSnapshot> snapshots = [];
        List<DocumentReference> refs = [];

        for (var item in cartItems) {
          DocumentReference docRef = _productCollection.doc(item.product.id);
          DocumentSnapshot snapshot = await transaction.get(docRef);

          snapshots.add(snapshot);
          refs.add(docRef);
        }

        for (int i = 0; i < cartItems.length; i++) {
          var item = cartItems[i];
          var snapshot = snapshots[i];
          var docRef = refs[i];

          if (snapshot.exists) {
            var data = snapshot.data() as Map<String, dynamic>;
            int currentStock = data['stock'] ?? 0;
            int newStock = currentStock + item.quantity;

            transaction.update(docRef, {'stock': newStock});
          }
        }
      });
      print("Đã hoàn kho thành công cho toàn bộ sản phẩm.");
    } catch (e) {
      print("Lỗi hệ thống khi hoàn kho: $e");
      rethrow;
    }
  }
}
