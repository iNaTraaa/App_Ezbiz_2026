import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';

// Lớp này dùng để quản lý thông tin người dùng
// Bao gồm: cập nhật hồ sơ và lấy thông tin người dùng
class UserController {
  // Cập nhật thông tin người dùng lên Firestore
  // Trả về true nếu thành công, false nếu thất bại
  Future<bool> updateUserInfo(UserModel user) async {
    try {
      print("--- DEBUG EZBIZ: BẮT ĐẦU LƯU ---");

      // Kiểm tra ID có hợp lệ không
      if (user.id == null || user.id!.isEmpty) {
        print("!!! LỖI: user.id đang bị NULL hoặc RỖNG. Không thể lưu.");
        return false;
      }

      print("Document ID đang sử dụng: ${user.id}");
      print("Dữ liệu JSON: ${user.toJson()}");

      // Dùng set với merge:true để cập nhật hoặc tạo mới nếu chưa có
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

  // Lấy thông tin người dùng từ Firestore theo userId
  // Trả về UserModel nếu tìm thấy, null nếu không có
  Future<UserModel?> getUserInfo(String userId) async {
    try {
      // Truy vấn document trong collection 'users'
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();

      if (doc.exists) {
        // Chuyển dữ liệu sang dạng Map
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

        // Gán ID document vào dữ liệu để Model có thể sử dụng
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
}
