import 'package:flutter/material.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class CustomProductImage extends StatelessWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;

  const CustomProductImage({
    super.key,
    this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasValidUrl = imageUrl != null &&
        imageUrl!.trim().isNotEmpty &&
        (imageUrl!.startsWith('http://') || imageUrl!.startsWith('https://'));

    Widget imageWidget;
    if (!hasValidUrl) {
      imageWidget = _buildDefaultWidget();
    } else {
      imageWidget = Image.network(
        imageUrl!,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _buildDefaultWidget(),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return placeholder ??
              Container(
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
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: imageWidget);
    }
    return imageWidget;
  }

  Widget _buildDefaultWidget() {
    final double baseDimension = width ?? height ?? 80.0;
    final double paddingValue = (baseDimension * 0.22).clamp(6.0, 24.0);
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
            size: (baseDimension * 0.35).clamp(16.0, 40.0),
          ),
        ),
      ),
    );
  }
}

