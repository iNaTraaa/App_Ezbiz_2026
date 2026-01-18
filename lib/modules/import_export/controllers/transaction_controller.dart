import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';

// Lớp này dùng để quản lý lịch sử nhập/xuất kho
// Bao gồm: tạo giao dịch, xóa giao dịch, lấy lịch sử giao dịch
class TransactionController {
  // Đối tượng Firestore để truy cập database
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Đối tượng Firebase Auth để lấy thông tin người dùng hiện tại
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Lấy collection "transactions" (lịch sử giao dịch) của người dùng
  CollectionReference get _transactionCollection {
    final User? user = _auth.currentUser;
    return _db.collection('users').doc(user!.uid).collection('transactions');
  }

  // Xóa một giao dịch khỏi lịch sử
  Future<void> deleteTransaction(String id) async {
    await _transactionCollection.doc(id).delete();
  }

  // Lấy danh sách lịch sử giao dịch
  // Sắp xếp theo thời gian mới nhất lên đầu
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
  // type = 'import' là nhập kho, type = 'export' là xuất kho
  Future<void> processStockChange({
    required Product product,
    required int quantity,
    required String type,
    String note = '',
  }) async {
    // Tính số lượng tồn kho mới
    int newStock =
        type == 'import' ? product.stock + quantity : product.stock - quantity;

    // Sử dụng batch để thực hiện nhiều thao tác cùng lúc
    WriteBatch batch = _db.batch();

    // Tạo bản ghi giao dịch mới
    DocumentReference transDoc = _transactionCollection.doc();
    batch.set(transDoc, {
      'productId': product.id,
      'productName': product.name,
      'type': type,
      'quantity': quantity,
      'stockAfter': newStock,
      'priceAtTime': product.price,
      'totalValue': quantity * product.price,
      'timestamp': FieldValue.serverTimestamp(),
      'note': note,
    });

    // Cập nhật số lượng tồn kho của sản phẩm
    DocumentReference productDoc = _db
        .collection('users')
        .doc(_auth.currentUser!.uid)
        .collection('inventory')
        .doc(product.id);
    batch.update(productDoc, {'stock': newStock});

    // Thực hiện cả 2 thao tác cùng lúc
    await batch.commit();
  }
}
