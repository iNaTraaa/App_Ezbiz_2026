import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/models/category_model.dart';
import 'package:ezbiz/models/order_model.dart';
import 'package:ezbiz/models/transaction_model.dart';
import 'package:ezbiz/models/user_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/models/supplier_model.dart';
import 'package:intl/intl.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Lấy collection "inventory" của riêng từng người dùng
  CollectionReference get _productCollection {
    final User? user = _auth.currentUser;
    if (user == null) {
      throw Exception("Người dùng chưa đăng nhập!");
    }
    // Đường dẫn: users/{uid}/inventory
    return _db.collection('users').doc(user.uid).collection('inventory');
  }

  // Create: Thêm sản phẩm mới vào kho
  Future<void> addProduct(Product product) async {
    final User? user = _auth.currentUser;
    if (user == null) return;

    // Tham chiếu đến document sản phẩm mới (tự sinh ID)
    DocumentReference productDoc =
        _db.collection('users').doc(user.uid).collection('inventory').doc();

    WriteBatch batch = _db.batch();

    // 1. Lệnh thêm sản phẩm vào bộ sưu tập 'inventory'
    // Lưu ý: Gán ID vừa tạo vào object product trước khi lưu
    product.id = productDoc.id;
    batch.set(productDoc, product.toMap());

    // 2. Kiểm tra nếu có số lượng tồn kho ban đầu > 0 thì tạo phiếu Nhập kho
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
        'stockAfter':
            product.stock, // Tồn kho sau GD chính là số lượng nhập đầu tiên
        'priceAtTime': product.price,
        'totalValue': product.stock * product.price,
        'timestamp': FieldValue.serverTimestamp(),
        'note': 'Nhập kho ban đầu khi thêm sản phẩm mới',
      });
    }

    // Thực thi đồng thời cả 2 lệnh
    await batch.commit();
  }

  // Read: Lấy danh sách sản phẩm
  // Chỉ lấy những gì nằm trong thư mục inventory của người dùng
  Stream<List<Product>> get products {
    return _productCollection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return Product.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Update: Cập nhật thông tin sản phẩm
  Future<void> updateProduct(Product product) async {
    try {
      await _productCollection.doc(product.id).update(product.toMap());
    } catch (e) {
      print("Lỗi khi cập nhật sản phẩm: $e");
      rethrow;
    }
  }

  // Delete: Xóa sản phẩm khỏi kho
  Future<void> deleteProduct(String id) async {
    try {
      await _productCollection.doc(id).delete();
    } catch (e) {
      print("Lỗi khi xóa sản phẩm: $e");
      rethrow;
    }
  }

  // Lấy colection supplier của riêng từng người dùng
  CollectionReference get _supplierCollection {
    final User? user = _auth.currentUser;
    return _db.collection('users').doc(user!.uid).collection('suppliers');
  }

  // Create: Thêm nhà cung cấp
  Future<void> addSupplier(Supplier supplier) async {
    await _supplierCollection.add(supplier.toMap());
  }

  // Read: Lấy danh sách nhà cung cấp
  Stream<List<Supplier>> get suppliers {
    return _supplierCollection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return Supplier.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Update: Sửa nhà cung cấp
  Future<void> updateSupplier(Supplier supplier) async {
    await _supplierCollection.doc(supplier.id).update(supplier.toMap());
  }

  // Delete: Xóa nhà cung cấp
  Future<void> deleteSupplier(String id) async {
    await _supplierCollection.doc(id).delete();
  }

  // Lấy danh sách sản phẩm theo nhà cung cấp
  // Lấy danh sách sản phẩm thuộc về một nhà cung cấp cụ thể
  Stream<List<Product>> getProductsBySupplier(String supplierName) {
    final User? user = _auth.currentUser;
    return _db
        .collection('users')
        .doc(user!.uid)
        .collection('inventory')
        .where('provider', isEqualTo: supplierName) // Lọc theo tên nhà cung cấp
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) =>
              Product.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    });
  }

  // Hàm lấy danh sách tên các phân loại hàng (không trùng lặp)
  Stream<List<String>> getCategoryNames() {
    final User? user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    return _db
        .collection('users')
        .doc(user.uid)
        .collection('inventory')
        .snapshots()
        .map((snapshot) {
      // 1. Trích xuất trường 'category' từ tất cả sản phẩm trong kho
      // 2. Loại bỏ các giá trị rỗng hoặc null
      // 3. Sử dụng .toSet() để tự động xóa các tên phân loại trùng nhau
      final categories = snapshot.docs
          .map((doc) => doc.data()['category'] as String? ?? '')
          .where((cat) => cat.isNotEmpty)
          .toSet()
          .toList();

      // 4. Sắp xếp danh sách theo thứ tự bảng chữ cái để hiển thị đẹp hơn
      categories.sort();
      return categories;
    });
  }

  // Hàm Nhập kho: Cộng dồn số lượng vào sản phẩm hiện có
  Future<void> restockProduct(String productId, int addedQuantity) async {
    try {
      // Lấy dữ liệu hiện tại của sản phẩm
      DocumentSnapshot doc = await _productCollection.doc(productId).get();

      if (doc.exists) {
        int currentStock = (doc.data() as Map<String, dynamic>)['stock'] ?? 0;

        // Cập nhật số lượng mới
        await _productCollection.doc(productId).update({
          'stock': currentStock + addedQuantity,
        });
      }
    } catch (e) {
      print("Lỗi khi nhập kho: $e");
      rethrow;
    }
  }

  //  Collection Danh mục
  // Lấy đường dẫn đến bộ sưu tập categories của người dùng hiện tại
  CollectionReference get _categoryCollection {
    final User? user = _auth.currentUser;
    if (user == null) throw Exception("Người dùng chưa đăng nhập");
    return _db.collection('users').doc(user.uid).collection('categories');
  }

  // Create: Thêm danh mục mới chỉ với tên
  Future<void> addCategory(String name) async {
    await _categoryCollection.add({'name': name});
  }

  // Update: Cập nhật thông tin danh mục
  Future<void> updateCategory(Category category) async {
    await _categoryCollection.doc(category.id).update(category.toMap());
  }

  // Delete: Xóa danh mục theo ID
  Future<void> deleteCategory(String id) async {
    await _categoryCollection.doc(id).delete();
  }

  // Các Stream lấy dữ liệu Danh mục
  // Stream lấy danh sách tất cả danh mục để hiển thị
  Stream<List<Category>> get categories {
    return _categoryCollection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return Category.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Stream đếm số lượng sản phẩm trong từng danh mục
  Stream<Map<String, int>> get categoryCounts {
    return products.map((productList) {
      Map<String, int> counts = {};
      for (var p in productList) {
        // Cộng dồn số lượng cho mỗi category xuất hiện
        counts[p.category] = (counts[p.category] ?? 0) + 1;
      }
      return counts;
    });
  }

  // Các Stream lọc Sản phẩm theo Danh mục
  // Dùng cho trang CategoryDetailPage: Lấy sản phẩm theo tên danh mục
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

  // Lấy dữ liệu từ chính collection mà trang "Category List"
  Stream<List<String>> getExistingCategories() {
    final User? user = _auth.currentUser;
    return _db
        .collection('users')
        .doc(user!.uid)
        .collection('categories') // Tên collection quản lý Category của bạn
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => doc.data()['name'] as String).toList();
    });
  }

  // Hàm lọc sản phẩm
  Stream<List<Product>> getFilteredProducts(String category) {
    final User? user = _auth.currentUser;
    var query = _db.collection('users').doc(user!.uid).collection('inventory');

    // Nếu chọn "Phân loại", trả về toàn bộ sản phẩm
    if (category == "Phân loại") {
      return query.snapshots().map((snapshot) {
        return snapshot.docs
            .map((doc) =>
                Product.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList();
      });
    }

    // Nếu chọn danh mục cụ thể => lọc dữ liệu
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

  // Colection Transition
  //  Collection Lịch sử giao dịch
  CollectionReference get _transactionCollection {
    final User? user = _auth.currentUser;
    return _db.collection('users').doc(user!.uid).collection('transactions');
  }

  // Hàm xử lý Nhập/Xuất Kho

  // Xóa lịch sử nhập/xuất
  Future<void> deleteTransaction(String id) async {
    await _transactionCollection.doc(id).delete();
  }

  // Stream lấy lịch sử giao dịch (mới nhất hiện lên đầu)
  Stream<List<InventoryTransaction>> get transactionHistory {
    return _transactionCollection
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return InventoryTransaction.fromMap(
            doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Hàm xử lí nhập xuất kho
  Future<void> processStockChange({
    required Product product,
    required int quantity,
    required String type,
    String note = '',
  }) async {
    // ... đoạn tính toán newStock giữ nguyên ...
    int newStock =
        type == 'import' ? product.stock + quantity : product.stock - quantity;

    WriteBatch batch = _db.batch();

    // Cập nhật lệnh tạo giao dịch: Thêm trường stockAfter
    DocumentReference transDoc = _transactionCollection.doc();
    batch.set(transDoc, {
      'productId': product.id,
      'productName': product.name,
      'type': type,
      'quantity': quantity,
      'stockAfter': newStock, // LƯU SỐ TỒN SAU GD VÀO ĐÂY
      'priceAtTime': product.price,
      'totalValue': quantity * product.price,
      'timestamp': FieldValue.serverTimestamp(),
      'note': note,
    });

    // Lệnh cập nhật kho giữ nguyên
    DocumentReference productDoc = _db
        .collection('users')
        .doc(_auth.currentUser!.uid)
        .collection('inventory')
        .doc(product.id);
    batch.update(productDoc, {'stock': newStock});

    await batch.commit();
  }

// Lấy sản phẩm dựa trên mã SKU
  Future<Product?> getProductBySKU(String sku) async {
    print("---------- DEBUG DATABASE ----------");
    print("1. SKU nhận từ Camera: '$sku'");
    print("2. Độ dài chuỗi SKU: ${sku.length}");

    try {
      // SỬA TẠI ĐÂY: Sử dụng _productCollection thay vì _db.collection('products')
      var snapshot = await _productCollection
          .where('sku', isEqualTo: sku.trim())
          .limit(1) // Chỉ lấy 1 kết quả duy nhất
          .get();

      print(
          "3. Số lượng sản phẩm khớp trong DB của bạn: ${snapshot.docs.length}");

      if (snapshot.docs.isNotEmpty) {
        var data = snapshot.docs.first.data() as Map<String, dynamic>;
        print("4. Dữ liệu tìm thấy: ${data['name']}");
        return Product.fromMap(data, snapshot.docs.first.id);
      } else {
        print("=> KHÔNG TÌM THẤY SKU NÀY TRONG KHO CỦA BẠN.");

        // Kiểm tra dữ liệu thực tế để đối chiếu SKU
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

  // Cập nhật số lượng tồn kho sau khi bán (Đã sửa đường dẫn)
  Future<void> updateProductStock(String productId, int quantitySold) async {
    try {
      // SỬA TẠI ĐÂY: Sử dụng _productCollection.doc(productId)
      DocumentReference docRef = _productCollection.doc(productId);

      await _db.runTransaction((transaction) async {
        DocumentSnapshot snapshot = await transaction.get(docRef);
        if (snapshot.exists) {
          var data = snapshot.data() as Map<String, dynamic>;
          int currentStock = data['stock'] ?? 0;
          int newStock = currentStock - quantitySold;

          if (newStock < 0) newStock = 0; // Đảm bảo không bị âm kho

          transaction.update(docRef, {'stock': newStock});
        }
      });
      print("Cập nhật kho thành công cho sản phẩm: $productId");
    } catch (e) {
      print("Lỗi cập nhật kho: $e");
      throw e;
    }
  }

  // Cập nhật user
  Future<bool> updateUserInfo(UserModel user) async {
    try {
      print("--- DEBUG EZBIZ: BẮT ĐẦU LƯU ---");

      // Kiểm tra ID có bị null không
      if (user.id == null || user.id!.isEmpty) {
        print("!!! LỖI: user.id đang bị NULL hoặc RỖNG. Không thể lưu.");
        return false;
      }

      print("Document ID đang sử dụng: ${user.id}");
      print("Dữ liệu JSON: ${user.toJson()}");

      // Sử dụng .set với SetOptions(merge: true) thay cho .update
      // .set sẽ tạo mới document nếu nó chưa tồn tại, giúp tránh lỗi logic
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.id)
          .set(user.toJson(), SetOptions(merge: true));

      print("--- DEBUG EZBIZ: CẬP NHẬT THÀNH CÔNG ---");
      return true;
    } catch (e, stacktrace) {
      print("!!! LỖI FIREBASE CỤ THỂ: $e");
      print("!!! VỊ TRÍ LỖI: $stacktrace");
      return false;
    }
  }

  // Lây thông tin user từ firebase
  Future<UserModel?> getUserInfo(String userId) async {
    try {
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();

      if (doc.exists) {
        // Lấy dữ liệu dạng Map
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

        // QUAN TRỌNG: Gán ID của document vào key '_id' để Model nhận được
        data['_id'] = doc.id;

        print("Dữ liệu lấy về thành công cho ID: ${doc.id}");
        return UserModel.fromJson(data);
      }
      print("Không tìm thấy Document cho ID: $userId");
      return null;
    } catch (e) {
      print("Lỗi khi lấy thông tin từ Firestore: $e");
      return null;
    }
  }

  // Tạo đơn hàng
// Trong class DatabaseService
  Future<String?> createOrder(OrderModel order) async {
    try {
      // Nếu model chưa có sellerId, có thể lấy lại từ Auth ở đây
      String? currentUid = FirebaseAuth.instance.currentUser?.uid;

      Map<String, dynamic> data = order.toJson();
      if (data['sellerId'] == null) {
        data['sellerId'] = currentUid;
      }

      DocumentReference docRef =
          await FirebaseFirestore.instance.collection('orders').add(data);

      return docRef.id;
    } catch (e) {
      return null;
    }
  }
}

// Class định dạng tiền VN
class CurrencyFormat {
  static String format(double amount) {
    // Sử dụng locale 'vi_VN' để có dấu chấm phân cách hàng nghìn (.)
    final formatter = NumberFormat.currency(locale: 'vi_VN', symbol: 'vnđ');
    return formatter.format(amount);
  }
}
