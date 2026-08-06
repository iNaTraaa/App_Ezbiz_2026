import 'dart:async';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/import_export/services/transaction_service.dart';

class TransactionController {
  // Lấy lịch sử giao dịch (Sử dụng Generator Stream bất đồng bộ có độ trễ để tự động reload mỗi 5s)
  Stream<List<InventoryTransaction>> get transactionHistory async* {
    while (true) {
      final list = await TransactionService.getTransactions();
      yield list;
      await Future.delayed(const Duration(seconds: 10));
    }
  }

  // Xử lý nhập/xuất kho 
  Future<void> processStockChange({
    required Product product,
    required int quantity,
    required String type,
    String note = '',
  }) async {
    try {
      final success = await TransactionService.createTransaction(
        productId: product.id,
        type: type,
        quantity: quantity,
        note: note,
      );
      if (!success) {
        throw Exception("API trả về lỗi khi xử lý giao dịch kho");
      }
    } catch (e) {
      print("Lỗi processStockChange: $e");
      rethrow;
    }
  }

  // Xóa giao dịch kho
  Future<bool> deleteTransaction(String id) async {
    return await TransactionService.deleteTransaction(id);
  }
}