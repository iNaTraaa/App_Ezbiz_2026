class Supplier {
  String id;
  String name;
  String phone;
  String email;
  String address;
  String description;
  String? imageUrl; // Chuỗi Base64
  final List<String> categories;
  final double debt;

  Supplier({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    required this.description,
    this.imageUrl,
    required this.categories,
    required this.debt,
  });

  // --- PHẦN SỬA LỖI TẠI ĐÂY ---
  // Chuyển sang Map để lưu Firestore
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phone': phone,
      'email': email,
      'address': address,
      'description': description,
      'imageUrl': imageUrl,
      'categories': categories, // BẮT BUỘC PHẢI CÓ DÒNG NÀY ĐỂ LƯU
      'debt': debt, // BẮT BUỘC PHẢI CÓ DÒNG NÀY ĐỂ LƯU
    };
  }

  // Chuyển từ Firestore sang Object
  factory Supplier.fromMap(Map<String, dynamic> data, String id) {
    return Supplier(
      id: id,
      name: data['name'] ?? '',
      phone: data['phone'] ?? '',
      email: data['email'] ?? '',
      address: data['address'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'],
      // Phải đảm bảo key 'category' khớp chính xác với key trong toMap()
      categories: List<String>.from(data['categories'] ?? []),
      debt: (data['debt'] ?? 0).toDouble(),
    );
  }
}
