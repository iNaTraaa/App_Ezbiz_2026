import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/models/category_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/models/product_model.dart';
import 'package:ezbiz/models/supplier_model.dart';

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
    try {
      await _productCollection.add(product.toMap());
    } catch (e) {
      print("Lỗi khi thêm sản phẩm: $e");
      rethrow;
    }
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
  Stream<List<Product>> getProductsBySupplier(String supplierName) {
    return _productCollection
        .where('provider',
            isEqualTo: supplierName) // Lọc sản phẩm theo tên nhà cung cấp
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Product.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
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

  // 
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
}
