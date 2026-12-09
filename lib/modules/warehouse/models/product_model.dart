class Product {
  String id;
  String name;
  String sku;
  String category;
  double price;
  int stock;
  String provider;
  String description;
  String? imageUrl;

  Product({
    required this.id,
    required this.name,
    required this.sku,
    this.category = 'Chưa phân loại',
    required this.price,
    required this.stock,
    required this.provider,
    required this.description,
    this.imageUrl,
  });

  factory Product.fromMap(Map<String, dynamic> data, String documentId) {
    return Product(
      id: documentId,
      name: data['name'] ?? '',
      sku: data['sku'] ?? '',
      category: data['category'] ?? 'Chưa phân loại',
      price: (data['price'] ?? 0).toDouble(),
      stock: data['stock'] ?? 0,
      provider: data['provider'] ?? 'Chưa có thông tin',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'sku': sku,
      'category': category,
      'price': price,
      'stock': stock,
      'provider': provider,
      'description': description,
      'imageUrl': imageUrl,
    };
  }

  // Getter
  String get displayName {
    if (name.isNotEmpty) {
      return name;
    } else if (sku.isNotEmpty) {
      return "SKU: $sku";
    } else {
      return "Sản phẩm chưa có tên";
    }
  }

  String get displayImageUrl {
    if (imageUrl == null || imageUrl!.trim().isEmpty) {
      return 'lib/assets/images/no-img.png';
    }
    return imageUrl!;
  }

  bool get hasValidImage {
    return imageUrl != null &&
        imageUrl!.trim().isNotEmpty &&
        (imageUrl!.startsWith('http://') || imageUrl!.startsWith('https://'));
  }
}
