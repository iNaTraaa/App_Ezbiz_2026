import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/models/user_model.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  Future<void> _saveUserToFirestore(
    User user, {
    String? fullName,
    String? mst,
  }) async {
    await _db.collection('users').doc(user.uid).set({
      'fullName': fullName ?? user.displayName ?? '',
      'email': user.email ?? '',
      'mst': mst ?? '',
      'lastLogin': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)); // Sử dụng merge để không ghi đè mất dữ liệu cũ
  }

  // Đăng ký (Email/Password)
  Future<String> register(UserModel user, String password) async {
    if (password.length < 6) {
      return "Mật khẩu phải có ít nhất 6 ký tự!";
    }

    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: user.email!,
        password: password,
      );

      if (result.user != null) {
        await _saveUserToFirestore(
          result.user!,
          fullName: user.fullName,
          mst: user.mst,
        );
      }

      return "Đăng ký thành công!";
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        return "Email này đã được đăng ký bởi người khác.";
      } else if (e.code == 'weak-password') {
        return "Mật khẩu quá yếu.";
      }
      return e.message ?? "Lỗi xác thực từ Firebase.";
    } catch (e) {
      return "Đã xảy ra lỗi không xác định: ${e.toString()}";
    }
  }

// Kiểm tra email có tồn tại chưa 
Future<bool> checkEmailExists(String email) async {
  try {
    // Phương thức này sẽ trả về danh sách các phương thức đăng nhập của email này
    final list = await _auth.fetchSignInMethodsForEmail(email);
    // Nếu list không trống => email tồn tại
    return list.isNotEmpty;
  } catch (e) {
    print("Lỗi kiểm tra email: $e");
    return false;
  }
}


  // Đăng nhập bằng google
  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Tạo chứng chỉ xác thực 
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Đăng nhập vào Firebase
      UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      // Lưu profile nếu là user mới
      if (userCredential.additionalUserInfo?.isNewUser ?? false) {
        await _saveUserToFirestore(userCredential.user!);
      }
      return userCredential;
    } on FirebaseAuthException catch (e) {
      print("Lỗi xác thực Google: ${e.message}");
      return null;
    } catch (e) {
      print("Lỗi hệ thống Google Sign-In: $e");
      return null;
    }
  }

  //  Đăng nhập(Email/Password)
  Future<String> login(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
      return "success";
    } on FirebaseAuthException catch (e) {
      print("Mã lỗi thực tế từ Firebase: ${e.code}");

      // Cập nhật điều kiện bắt lỗi: Thêm 'invalid-credential'
      if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        return "Email hoặc mật khẩu không chính xác.";
      }
      return e.message ?? "Lỗi đăng nhập từ Firebase.";
    } catch (e) {
      return "Đã xảy ra lỗi không xác định: ${e.toString()}";
    }
  }

  // Lấy thông tin user
  Future<UserModel?> getProfile() async {
    try {
      User? currentUser = _auth.currentUser;
      if (currentUser != null) {
        // Truy xuất dữ liệu từ Firestore dựa trên UID
        DocumentSnapshot doc = await _db
            .collection('users')
            .doc(currentUser.uid)
            .get();

        if (doc.exists) {
          Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
          return UserModel(
            fullName: data['fullName'] ?? '',
            email: data['email'] ?? '',
            mst: data['mst'] ?? '',
          );
        }
      }
    } catch (e) {
      print("Lỗi GetProfile: $e");
    }
    return null;
  }

  // Đăng xuất
  Future<void> signOut() async {
    try {
      // Đăng xuất khỏi Firebase
      await _auth.signOut();
      // Đăng xuất khỏi Google để xóa session cũ
      await _googleSignIn.signOut();
    } catch (e) {
      print("Lỗi khi đăng xuất: $e");
    }
  }
}
