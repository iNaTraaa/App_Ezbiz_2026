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
    // Null || Rỗng (Hiển thị ảnh sản phẩm mặc định)
    if (imageUrl == null || imageUrl!.trim().isEmpty) {
      return _buildDefaultImage();
    }

    try {
      String resolvedUrl = imageUrl!.trim();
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
            return Container(
              width: width,
              height: height,
              color: Colors.grey.shade100,
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          },
          // Hiển thị ảnh mặc định khi link ảnh bị lỗi 404/hỏng
          errorBuilder: (context, error, stackTrace) => _buildDefaultImage(),
        );
      }

      return _buildDefaultImage();
    } catch (e) {
      return _buildDefaultImage();
    }
  }

  // Widget hiển thị khi hình ảnh bị lỗi hoặc rỗng -> Trả về ảnh sản phẩm mặc định tinh gọn
  Widget _buildDefaultImage() {
    final double paddingValue = (width * 0.22).clamp(6.0, 24.0);
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFF3F4F6),
      padding: EdgeInsets.all(paddingValue),
      child: Image.asset(
        AppConfig.defaultProductImage,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: Colors.grey.shade400,
            size: (width * 0.35).clamp(16.0, 40.0),
          ),
        ),
      ),
    );
  }
}
