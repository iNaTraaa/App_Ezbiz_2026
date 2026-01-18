import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/auth/models/user_model.dart';
import 'package:google_sign_in/google_sign_in.dart';

// Lớp này chứa các hàm xác thực với Firebase
// Bao gồm: đăng ký, đăng nhập, đăng nhập Google, lấy profile, đăng xuất
class AuthService {
  // Đối tượng Firebase Auth để xác thực
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Đối tượng Firestore để lưu trữ dữ liệu người dùng
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Đối tượng Google Sign In để đăng nhập bằng Google
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // Lưu thông tin người dùng vào Firestore
  // Sử dụng merge để không ghi đè dữ liệu cũ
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
    }, SetOptions(merge: true));
  }

  // Đăng ký tài khoản mới bằng email và mật khẩu
  // Trả về thông báo kết quả
  Future<String> register(UserModel user, String password) async {
    if (password.length < 6) {
      return "Mật khẩu phải có ít nhất 6 ký tự!";
    }

    try {
      // Tạo tài khoản mới trên Firebase Auth
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: user.email!,
        password: password,
      );

      // Lưu thông tin người dùng vào Firestore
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

  // Kiểm tra email đã tồn tại trong hệ thống chưa
  Future<bool> checkEmailExists(String email) async {
    try {
      final list = await _auth.fetchSignInMethodsForEmail(email);
      return list.isNotEmpty;
    } catch (e) {
      print("Lỗi kiểm tra email: $e");
      return false;
    }
  }

  // Đăng nhập bằng tài khoản Google
  // Trả về UserCredential nếu thành công, null nếu thất bại
  Future<UserCredential?> signInWithGoogle() async {
    try {
      // Hiển thị màn hình chọn tài khoản Google
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      // Lấy thông tin xác thực từ Google
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Tạo chứng chỉ xác thực cho Firebase
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Đăng nhập vào Firebase bằng chứng chỉ Google
      UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      // Nếu là người dùng mới thì lưu thông tin vào Firestore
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

  // Đăng nhập bằng email và mật khẩu
  // Trả về "success" nếu thành công, thông báo lỗi nếu thất bại
  Future<String> login(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
      return "success";
    } on FirebaseAuthException catch (e) {
      print("Mã lỗi thực tế từ Firebase: ${e.code}");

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

  // Lấy thông tin profile của người dùng hiện tại từ Firestore
  Future<UserModel?> getProfile() async {
    try {
      User? currentUser = _auth.currentUser;
      if (currentUser != null) {
        DocumentSnapshot doc =
            await _db.collection('users').doc(currentUser.uid).get();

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

  // Đăng xuất khỏi Firebase và Google
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      await _googleSignIn.signOut();
    } catch (e) {
      print("Lỗi khi đăng xuất: $e");
    }
  }
}
