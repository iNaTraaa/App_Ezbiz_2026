import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Lưu thông tin User mới
  Future<void> saveUserData(UserModel user) async {
    await _db.collection('users').doc(user.uid).set(user.toMap());
  }

  // Lấy thông tin User hiện tại
  Future<UserModel> getUserData(String uid) async {
    var doc = await _db.collection('users').doc(uid).get();
    return UserModel.fromMap(doc.data()!, doc.id);
  }
}