import 'package:flutter/material.dart';
import '../../../models/user_model.dart';
import '../services/auth_service.dart';

class RegisterPage extends StatefulWidget {
  @override
  _RegisterPageState createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mstController = TextEditingController();
  final _passController = TextEditingController();
  final _authService = AuthService();

  void _handleRegister() async {
  final name = _nameController.text.trim();
  final email = _emailController.text.trim();
  final mst = _mstController.text.trim();
  final password = _passController.text; 

 
  if (name.isEmpty || email.isEmpty || mst.isEmpty || password.isEmpty) {
    _showSnackBar("Vui lòng nhập đầy đủ thông tin!", Colors.orange);
    return;
  }


  final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
  if (!emailRegex.hasMatch(email)) {
    _showSnackBar("Email không đúng định dạng!", Colors.redAccent);
    return;
  }


  if (password.length < 6) {
    _showSnackBar("Mật khẩu phải có ít nhất 6 ký tự!", Colors.redAccent);
    return;
  }


  UserModel newUser = UserModel(
    fullName: name,
    email: email,
    mst: mst,
    password: password,
  );


  String result = await _authService.register(newUser);

  if (result == "Đăng ký thành công!" || result == "SUCCESS") {
    _showSnackBar("Đăng ký thành công!", Colors.green);
    Future.delayed(Duration(seconds: 1), () {
      if (mounted) Navigator.pop(context); 
    });
  } else {
    // Hiển thị lỗi cụ thể từ server (ví dụ: "Email đã tồn tại")
    _showSnackBar(result, Colors.red);
  }
}

// Hàm hỗ trợ hiển thị SnackBar nhanh
void _showSnackBar(String message, Color color) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Đăng ký tài khoản")),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(labelText: "Họ và Tên"),
            ),
            TextField(
              controller: _emailController,
              decoration: InputDecoration(labelText: "Email"),
            ),
            TextField(
              controller: _mstController,
              decoration: InputDecoration(labelText: "Mã số thuế"),
            ),
            TextField(
              controller: _passController,
              decoration: InputDecoration(labelText: "Mật khẩu"),
              obscureText: true,
            ),
            SizedBox(height: 30),
            ElevatedButton(onPressed: _handleRegister, child: Text("Đăng ký")),
          ],
        ),
      ),
    );
  }
}
