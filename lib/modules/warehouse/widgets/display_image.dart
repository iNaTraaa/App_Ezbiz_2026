import 'package:flutter/material.dart';
import 'package:ezbiz/core/constants/app_config.dart';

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
    // Null || Rỗng (Hiển thị Icon mặc định)
    if (imageUrl == null || imageUrl!.isEmpty) {
      return Container(
        width: width,
        height: height,
        color: Colors.grey.shade300, 
        child: const Center(
          child: Icon(Icons.image, color: Colors.white, size: 40),
        ),
      );
    }

    try {
      String resolvedUrl = imageUrl!;
      if (resolvedUrl.startsWith('/static/')) {
        resolvedUrl = "${AppConfig.baseUrl}$resolvedUrl";
      }

      // Link url (Bắt đầu bằng http)
      if (resolvedUrl.startsWith('http')) {
        return Image.network(
          resolvedUrl,
          width: width,
          height: height,
          fit: fit,
          // Hiển thị đang load ảnh
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          },
          // Hiển thị link ảnh lỗi
          errorBuilder: (context, error, stackTrace) => _buildErrorWidget(),
        );
      }

      // Chuỗi BASE64 (Dữ liệu Firestore)
      // return Image.memory(
      //   base64Decode(imageUrl!),
      //   width: width,
      //   height: height,
      //   fit: fit,
      //   // Hiển thị icon lỗi nếu chuỗi Base64 bị hỏng
      //   errorBuilder: (context, error, stackTrace) => _buildErrorWidget(),
      // );
      return _buildErrorWidget();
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
