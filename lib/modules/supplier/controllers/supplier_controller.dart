import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/supplier/models/supplier_model.dart';

// Lớp này dùng để quản lý nhà cung cấp
// Bao gồm: thêm, sửa, xóa, lấy danh sách nhà cung cấp
class SupplierController {
  // Đối tượng Firestore để truy cập database
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Đối tượng Firebase Auth để lấy thông tin người dùng hiện tại
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Lấy collection "suppliers" của riêng từng người dùng
  CollectionReference get _supplierCollection {
    final User? user = _auth.currentUser;
    return _db.collection('users').doc(user!.uid).collection('suppliers');
  }

  // Thêm nhà cung cấp mới
  Future<void> addSupplier(Supplier supplier) async {
    await _supplierCollection.add(supplier.toMap());
  }

  // Lấy danh sách tất cả nhà cung cấp
  // Trả về Stream để tự động cập nhật khi có thay đổi
  Stream<List<Supplier>> get suppliers {
    return _supplierCollection.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return Supplier.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Cập nhật thông tin nhà cung cấp
  Future<void> updateSupplier(Supplier supplier) async {
    await _supplierCollection.doc(supplier.id).update(supplier.toMap());
  }

  // Xóa nhà cung cấp
  Future<void> deleteSupplier(String id) async {
    await _supplierCollection.doc(id).delete();
  }
}
