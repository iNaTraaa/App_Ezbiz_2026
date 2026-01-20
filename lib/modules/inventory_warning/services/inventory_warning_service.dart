import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:firebase_auth/firebase_auth.dart';

class InventoryWarningService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Lấy danh sách sản phẩm tồn kho thấp (≤ 10)
  Future<List<Product>> getLowStockProducts() async {
    final user = _auth.currentUser;
    if (user == null) return [];

    final snapshot = await _db
        .collection('users')
        .doc(user.uid)
        .collection('inventory')
        .get();

    return snapshot.docs
        .map((doc) => Product.fromMap(doc.data(), doc.id))
        .where((p) => p.stock <= 20)
        .toList();
  }

  /// Lấy danh sách sản phẩm bán chậm
  Future<List<Map<String, dynamic>>> getSlowMovingProducts() async {
    final user = _auth.currentUser;
    if (user == null) return [];

    // Lấy tất cả sản phẩm
    final productSnapshot = await _db
        .collection('users')
        .doc(user.uid)
        .collection('inventory')
        .get();

    final allProducts = productSnapshot.docs
        .map((doc) => Product.fromMap(doc.data(), doc.id))
        .toList();

    // Lấy đơn hàng
    final orderSnapshot = await _db
        .collection('orders')
        .where('sellerId', isEqualTo: user.uid)
        .get();

    // Đếm số lượng bán từ đơn completed
    Map<String, int> salesCount = {};
    for (var doc in orderSnapshot.docs) {
      final data = doc.data();
      if (data['status'] != 'completed') continue;

      final items = data['items'] as List<dynamic>? ?? [];
      for (var item in items) {
        final name = item['productName'] as String? ?? '';
        final qty = item['quantity'] as int? ?? 0;
        salesCount[name] = (salesCount[name] ?? 0) + qty;
      }
    }

    // Map sản phẩm theo tên
    Map<String, Product> productMap = {for (var p in allProducts) p.name: p};

    // Sắp xếp theo số lượng bán (ít nhất lên đầu)
    var sortedEntries = salesCount.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    return sortedEntries.map((e) {
      final p = productMap[e.key];
      return {
        'product': p,
        'name': e.key,
        'sales': e.value,
        'sku': p?.sku ?? 'N/A',
        'imageUrl': p?.imageUrl,
      };
    }).toList();
  }
}
