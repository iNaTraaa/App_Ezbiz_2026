import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/category/models/category_model.dart';

// Lớp này dùng để quản lý danh mục sản phẩm
// Bao gồm: thêm, sửa, xóa danh mục và đếm số sản phẩm trong mỗi danh mục
class CategoryController {
  // Đối tượng Firestore để truy cập database
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Đối tượng Firebase Auth để lấy thông tin người dùng hiện tại
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Lấy collection "inventory" (kho hàng) của người dùng
  CollectionReference get _productCollection {
    final User? user = _auth.currentUser;
    if (user == null) {
      throw Exception("Người dùng chưa đăng nhập!");
    }
    return _db.collection('users').doc(user.uid).collection('inventory');
  }

  // Lấy collection "categories" (danh mục) của người dùng
  CollectionReference get _categoryCollection {
    final User? user = _auth.currentUser;
    if (user == null) throw Exception("Người dùng chưa đăng nhập");
    return _db.collection('users').doc(user.uid).collection('categories');
  }

  // Thêm danh mục mới
  Future<void> addCategory(String name) async {
    await _categoryCollection.add({'name': name});
  }

  // Cập nhật thông tin danh mục
  Future<void> updateCategory(Category category) async {
    await _categoryCollection.doc(category.id).update(category.toMap());
  }

  // Xóa danh mục
  Future<void> deleteCategory(String id) async {
    await _categoryCollection.doc(id).delete();
  }

  // Lấy danh sách tất cả danh mục
  // Trả về Stream để tự động cập nhật khi có thay đổi
  Stream<List<Category>> get categories {
    return _categoryCollection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return Category.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Đếm số lượng sản phẩm trong từng danh mục
  // Trả về Map với key là tên danh mục, value là số lượng sản phẩm
  Stream<Map<String, int>> get categoryCounts {
    return _productCollection.snapshots().map((snapshot) {
      Map<String, int> counts = {};
      for (var doc in snapshot.docs) {
        var data = doc.data() as Map<String, dynamic>;
        String category = data['category'] ?? '';
        counts[category] = (counts[category] ?? 0) + 1;
      }
      return counts;
    });
  }

  // Lấy danh sách tên các danh mục đã tạo
  Stream<List<String>> getExistingCategories() {
    final User? user = _auth.currentUser;
    return _db
        .collection('users')
        .doc(user!.uid)
        .collection('categories')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => doc.data()['name'] as String).toList();
    });
  }
}
