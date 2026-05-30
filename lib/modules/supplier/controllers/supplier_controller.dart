import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/supplier/models/supplier_model.dart';
import 'package:intl/intl.dart';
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


  // Hàm tìm và thêm nhà cung cấp mới dựa theo tên
  Future<String> findOrCreateSupplier(String supplierName) async {
    final name = supplierName.trim();
    if (name.isEmpty) return "";

    try {
      // 1. Kiểm tra xem NCC đã tồn tại chưa (tìm theo tên)
      final query = await _supplierCollection
          .where('name', isEqualTo: name)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        // Nếu đã có, trả về ID của NCC đó
        return query.docs.first.id;
      } else {
        // 2. Nếu chưa có, tạo mới với các thông tin mặc định
        final newDoc = await _supplierCollection.add({
          'name': name,
          'phone': '',
          'email': '',
          'address': '',
          'description': 'Tự động tạo từ file Excel vào lúc ${DateFormat('HH:mm dd/MM/yyyy').format(DateTime.now())}',
          'imageUrl': null,
          'categories': [],
          'debt': 0.0,
        });
        return newDoc.id;
      }
    } catch (e) {
      print("Lỗi khi tìm/tạo NCC: $e");
      return "";
    }
  }
}
