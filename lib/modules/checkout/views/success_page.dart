import 'package:ezbiz/modules/home/views/main_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:confetti/confetti.dart';
import 'dart:math';

class SuccessPage extends StatefulWidget {
  const SuccessPage({super.key});

  @override
  State<SuccessPage> createState() => _SuccessPageState();
}

class _SuccessPageState extends State<SuccessPage> {
  late ConfettiController _controller;

  @override
  void initState() {
    super.initState();
    // Khởi tạo bộ điều khiển pháo hoa và cho chạy ngay lập tức
    _controller = ConfettiController(duration: const Duration(seconds: 3));
    _controller.play();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // 1. Nội dung chính của màn hình
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Icon thành công với hiệu ứng scale nhẹ
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.green,
                  size: 100,
                ),
                const SizedBox(height: 24),
                const Text(
                  "THANH TOÁN THÀNH CÔNG!",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2211C2),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  "Cảm ơn bạn đã tin dùng EzBiz.\nĐơn hàng của bạn đã được thanh toán.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
                const SizedBox(height: 40),
                // Nút bấm quay về trang chủ
                ElevatedButton(
                  onPressed: () => Get.to(const MainPage()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2211C2),
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: const Text(
                    "QUAY VỀ TRANG CHỦ",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),

          // Hiệu ứng pháo hoa bắn từ trên xuống 
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _controller,
              blastDirection: pi / 2, // Hướng bắn xuống dưới
              maxBlastForce: 5,
              minBlastForce: 2,
              emissionFrequency: 0.05,
              numberOfParticles: 20, // Số lượng mảnh vụn
              gravity: 0.1,
              colors: const [
                Colors.green,
                Colors.blue,
                Colors.pink,
                Colors.orange,
                Colors.purple
              ], 
            ),
          ),
        ],
      ),
    );
  }
}