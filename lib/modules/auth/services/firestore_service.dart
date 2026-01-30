import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';

// Lớp này dùng để thao tác với dữ liệu người dùng trên Firestore
// Bao gồm: lưu và lấy thông tin người dùng
class FirestoreService {
  // Đối tượng Firestore để truy cập database
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Lưu thông tin người dùng mới vào Firestore
  Future<void> saveUserData(UserModel user) async {
    await _db.collection('users').doc(user.uid).set(user.toMap());
  }

  // Lấy thông tin người dùng từ Firestore theo ID
  Future<UserModel> getUserData(String uid) async {
    var doc = await _db.collection('users').doc(uid).get();
    return UserModel.fromMap(doc.data()!, doc.id);
  }
}
