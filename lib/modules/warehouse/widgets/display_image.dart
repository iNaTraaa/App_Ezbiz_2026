import 'dart:convert';
import 'package:flutter/material.dart';

class DisplayImage extends StatelessWidget {
  final String? imageUrl;
  final double width;
  final double height;
  final BoxFit fit;

  const DisplayImage({
    super.key,
    required this.imageUrl,
    required this.width,
    required this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    // --- TRƯỜNG HỢP 1: NULL HOẶC RỖNG (Hiển thị Icon mặc định) ---
    if (imageUrl == null || imageUrl!.isEmpty) {
      return Container(
        width: width,
        height: height,
        color: Colors.grey.shade300, // Nền xám nhạt
        child: const Center(
          child: Icon(Icons.image, color: Colors.white, size: 40),
        ),
      );
    }

    try {
      // --- TRƯỜNG HỢP 2: LINK URL (Bắt đầu bằng http) ---
      if (imageUrl!.startsWith('http')) {
        return Image.network(
          imageUrl!,
          width: width,
          height: height,
          fit: fit,
          // HIỂN THỊ KHI ĐANG LOAD ẢNH
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          },
          // HIỂN THỊ KHI LINK ẢNH LỖI
          errorBuilder: (context, error, stackTrace) => _buildErrorWidget(),
        );
      }

      // --- TRƯỜNG HỢP 3: CHUỖI BASE64 (Dữ liệu Firestore) ---
      return Image.memory(
        base64Decode(imageUrl!),
        width: width,
        height: height,
        fit: fit,
        // Hiển thị icon lỗi nếu chuỗi Base64 bị hỏng
        errorBuilder: (context, error, stackTrace) => _buildErrorWidget(),
      );
    } catch (e) {
      // Bắt lỗi giải mã chuỗi Base64
      return _buildErrorWidget();
    }
  }

  // Widget hiển thị khi hình ảnh bị lỗi
  Widget _buildErrorWidget() {
    return Container(
      width: width,
      height: height,
      color: Colors.grey.shade200,
      child: const Center(
        child: Icon(Icons.broken_image, color: Colors.grey, size: 40),
      ),
    );
  }
}
