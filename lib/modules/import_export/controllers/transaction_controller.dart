import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';


class TransactionController {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Lấy collection "transactions"
  CollectionReference get _transactionCollection {
    final User? user = _auth.currentUser;
    if (user == null) throw "User not logged in";
    return _db.collection('users').doc(user.uid).collection('transactions');
  }

  // Xóa giao dịch
  Future<void> deleteTransaction(String id) async {
    await _transactionCollection.doc(id).delete();
  }

  // Lấy lịch sử giao dịch 
  Stream<List<InventoryTransaction>> get transactionHistory {
    return _transactionCollection
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return InventoryTransaction.fromMap(
            doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Xử lý nhập/xuất kho
  Future<void> processStockChange({
    required Product product,
    required int quantity,
    required String type,
    String note = '',
  }) async {
    try {
      final String uid = _auth.currentUser!.uid;
      int changeAmount = (type == 'import') ? quantity : -quantity;
      WriteBatch batch = _db.batch();

      // Tạo bản ghi giao dịch
      DocumentReference transDoc = _transactionCollection.doc();
      batch.set(transDoc, {
        'productId': product.id,
        'productName': product.name,
        'type': type,
        'quantity': quantity,
        'stockAfter': product.stock + changeAmount,
        'priceAtTime': product.price,
        'totalValue': quantity * product.price,
        'timestamp': FieldValue.serverTimestamp(),
        'note': note,
      });

      //  Cập nhật tồn kho bằng FieldValue.increment 
      DocumentReference productDoc = _db
          .collection('users')
          .doc(uid)
          .collection('inventory') 
          .doc(product.id);

      batch.update(productDoc, {
        'stock': FieldValue.increment(changeAmount),
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      
      await batch.commit();
      
      // Tích hợp lưu trữ kết quả phân tích kho hàng
      _updateInventoryAnalysis(uid, type, quantity, product.price);
      
    } catch (e) {
      rethrow; 
    }
  }

  /// Tự động cập nhật kết quả phân tích Nhập/Xuất vào Snapshot
  Future<void> _updateInventoryAnalysis(String uid, String type, int qty, double price) async {
    try {
      DateTime now = DateTime.now();
      String monthKey = "${now.year}_${now.month.toString().padLeft(2, '0')}";
      double value = qty * price;

      // Cập nhật tăng dần (Increment) trực tiếp trên Firestore
      String fieldName = (type == 'import') 
          ? 'monthlyImportValue.$monthKey' 
          : 'monthlyExportValue.$monthKey';

      await _db.collection('analysis_summaries').doc(uid).set({
        fieldName: FieldValue.increment(value),
        'lastInventoryUpdate': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
    } catch (e) {
      print("Lỗi cập nhật snapshot kho: $e");
    }
  }
}