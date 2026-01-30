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
    } catch (e) {
      // Chuyển lỗi thành chuỗi để phân tích
      String errorStr = e.toString().toLowerCase();

      // User không tồn tại
      if (errorStr.contains('user-not-found') ||
          errorStr.contains('error_user_not_found') ||
          errorStr.contains('no user record')) {
        return "Tài khoản không tồn tại. Vui lòng kiểm tra lại email.";
      }
      // Sai mật khẩu
      else if (errorStr.contains('wrong-password') ||
          errorStr.contains('error_wrong_password') ||
          errorStr.contains('password is invalid')) {
        return "Mật khẩu không chính xác.";
      }
      // Thông tin đăng nhập không hợp lệ
      else if (errorStr.contains('invalid-credential') ||
          errorStr.contains('invalid_login_credentials') ||
          errorStr.contains('invalid credential')) {
        return "Email hoặc mật khẩu không chính xác.";
      }
      // Email không hợp lệ
      else if (errorStr.contains('invalid-email') ||
          errorStr.contains('error_invalid_email') ||
          errorStr.contains('badly formatted')) {
        return "Email không hợp lệ.";
      }
      // Tài khoản bị vô hiệu hóa
      else if (errorStr.contains('user-disabled')) {
        return "Tài khoản đã bị vô hiệu hóa.";
      }
      // Quá nhiều lần thử
      else if (errorStr.contains('too-many-requests')) {
        return "Quá nhiều lần thử. Vui lòng thử lại sau.";
      }
      // Lỗi mạng
      else if (errorStr.contains('network')) {
        return "Lỗi kết nối mạng. Vui lòng kiểm tra internet.";
      }

      print("Lỗi đăng nhập không xác định: $e");
      return "Đăng nhập thất bại. Vui lòng thử lại.";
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
