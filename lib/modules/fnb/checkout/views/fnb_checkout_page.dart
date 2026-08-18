import 'package:flutter/material.dart';

class FnbCheckoutPage extends StatelessWidget {
  const FnbCheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Lập phiếu bán hàng FnB", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
      body: const Center(
        child: Text("Giao diện bán hàng FnB đang được thiết kế..."),
      ),
    );
  }
}
