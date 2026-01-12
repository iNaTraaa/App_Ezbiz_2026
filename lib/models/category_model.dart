class Category {
  String id;
  String name;

  Category({
    required this.id,
    required this.name,
  
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,

  
    };
  }

  factory Category.fromMap(Map<String, dynamic> data, String id) {
    return Category(
      id: id,
      name: data['name'] ?? '',

    );
  }
}