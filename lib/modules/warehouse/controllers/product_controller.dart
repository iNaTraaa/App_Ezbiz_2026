import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/checkout/models/cart_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:get/get.dart';

// Lớp này dùng để quản lý sản phẩm trong kho
// Bao gồm: thêm, sửa, xóa, lọc sản phẩm và xử lý nhập/xuất kho
class ProductController extends GetxController{
  // Đối tượng Firestore để truy cập database
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Đối tượng Firebase Auth để lấy thông tin người dùng hiện tại
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Lấy collection "inventory" của riêng từng người dùng
  // Mỗi người dùng có kho hàng riêng biệt
  CollectionReference get _productCollection {
    final User? user = _auth.currentUser;
    if (user == null) {
      throw Exception("Người dùng chưa đăng nhập!");
    }
    return _db.collection('users').doc(user.uid).collection('inventory');
  }

  // Thêm sản phẩm mới vào kho
  // Nếu có số lượng ban đầu > 0 thì tự động tạo phiếu nhập kho
  Future<void> addProduct(Product product) async {
    final User? user = _auth.currentUser;
    if (user == null) return;

    // Tạo document mới với ID tự động
    DocumentReference productDoc =
        _db.collection('users').doc(user.uid).collection('inventory').doc();

    // Sử dụng batch để thực hiện nhiều thao tác cùng lúc
    WriteBatch batch = _db.batch();

    // Gán ID vào sản phẩm và thêm vào batch
    product.id = productDoc.id;
    batch.set(productDoc, product.toMap());

    // Nếu có tồn kho ban đầu thì tạo phiếu nhập kho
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

    // Thực hiện cả 2 thao tác cùng lúc
    await batch.commit();
  }

  // Lấy danh sách tất cả sản phẩm trong kho
  // Trả về Stream để tự động cập nhật khi có thay đổi
  Stream<List<Product>> get products {
    return _productCollection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return Product.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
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
    return _db
        .collection('users')
        .doc(user!.uid)
        .collection('inventory')
        .where('provider', isEqualTo: supplierName)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) =>
              Product.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    });
  }

  // Lấy danh sách tên các danh mục (không trùng lặp)
  Stream<List<String>> getCategoryNames() {
    final User? user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    return _db
        .collection('users')
        .doc(user.uid)
        .collection('inventory')
        .snapshots()
        .map((snapshot) {
      // Lấy tất cả danh mục từ sản phẩm và loại bỏ trùng lặp
      final categories = snapshot.docs
          .map((doc) => doc.data()['category'] as String? ?? '')
          .where((cat) => cat.isNotEmpty)
          .toSet()
          .toList();

      // Sắp xếp theo thứ tự bảng chữ cái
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
    return _db
        .collection('users')
        .doc(user!.uid)
        .collection('inventory')
        .where('category', isEqualTo: categoryName)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) =>
              Product.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    });
  }

  // Lọc sản phẩm theo danh mục
  // Nếu chọn "Phân loại" thì trả về tất cả sản phẩm
  Stream<List<Product>> getFilteredProducts(String category) {
    final User? user = _auth.currentUser;
    var query = _db.collection('users').doc(user!.uid).collection('inventory');

    if (category == "Phân loại") {
      return query.snapshots().map((snapshot) {
        return snapshot.docs
            .map((doc) =>
                Product.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList();
      });
    }

    return query
        .where('category', isEqualTo: category)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) =>
              Product.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    });
  }

  // Tìm sản phẩm theo mã SKU (dùng cho quét barcode)
  Future<Product?> getProductBySKU(String sku) async {
    print("---------- DEBUG DATABASE ----------");
    print("1. SKU nhận từ Camera: '$sku'");
    print("2. Độ dài chuỗi SKU: ${sku.length}");

    try {
      // Tìm sản phẩm có SKU trùng khớp
      var snapshot = await _productCollection
          .where('sku', isEqualTo: sku.trim())
          .limit(1)
          .get();

      print(
          "3. Số lượng sản phẩm khớp trong DB của bạn: ${snapshot.docs.length}");

      if (snapshot.docs.isNotEmpty) {
        var data = snapshot.docs.first.data() as Map<String, dynamic>;
        print("4. Dữ liệu tìm thấy: ${data['name']}");
        return Product.fromMap(data, snapshot.docs.first.id);
      } else {
        print("=> KHÔNG TÌM THẤY SKU NÀY TRONG KHO CỦA BẠN.");

        // In ra một vài SKU mẫu để đối chiếu
        var checkData = await _productCollection.limit(2).get();
        print("5. Kiểm tra 2 SKU mẫu đang có trong kho của bạn để đối chiếu:");
        for (var doc in checkData.docs) {
          var d = doc.data() as Map<String, dynamic>;
          print("   - Tên: ${d['name']} | SKU thực tế trong DB: '${d['sku']}'");
        }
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
      // Chạy Transaction để đảm bảo tính nhất quán (tất cả cùng thành công hoặc cùng thất bại)
      await _db.runTransaction((transaction) async {
        for (var item in cartItems) {
          // Lấy đúng DocumentReference của sản phẩm trong kho của người dùng hiện tại
          DocumentReference docRef = _productCollection.doc(item.product.id);

          // Đọc dữ liệu thực tế hiện tại trên server
          DocumentSnapshot snapshot = await transaction.get(docRef);

          if (snapshot.exists) {
            var data = snapshot.data() as Map<String, dynamic>;
            int currentStock = data['stock'] ?? 0;

            // Tính toán số lượng mới sau khi trừ đi số khách đã mua
            int newStock = currentStock - item.quantity;

            // Chống trường hợp số lượng bị âm (đưa về 0 nếu khách mua lố)
            if (newStock < 0) newStock = 0;

            // Cập nhật giá trị mới vào Transaction
            transaction.update(docRef, {'stock': newStock});
          }
        }
      });
      print("Đã trừ kho thành công cho toàn bộ sản phẩm trong đơn hàng.");
    } catch (e) {
      print("Lỗi hệ thống khi trừ kho: $e");
      rethrow; // Đẩy lỗi ra ngoài để trang thanh toán có thể bắt được và báo cho khách
    }
  }
}
