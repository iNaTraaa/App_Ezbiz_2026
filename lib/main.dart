import 'package:flutter/material.dart';
// Thay 'ezbiz' bằng tên project của bạn trong pubspec.yaml
import 'package:ezbiz/modules/auth/views/login.dart'; 

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EZ Biz App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      // Thiết lập trang Đăng nhập là trang mặc định
      home: LoginPage(), 
    );
  }
}