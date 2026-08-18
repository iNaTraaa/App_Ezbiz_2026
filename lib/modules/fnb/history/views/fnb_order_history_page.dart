import 'package:flutter/material.dart';

class FnbOrderHistoryPage extends StatelessWidget {
  const FnbOrderHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Lịch sử bán hàng FnB", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
      body: const Center(
        child: Text("Giao diện lịch sử đơn hàng FnB đang được thiết kế..."),
      ),
    );
  }
}
