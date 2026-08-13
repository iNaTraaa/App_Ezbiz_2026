import 'dart:async';
import 'package:ezbiz/modules/warehouse/models/product_model.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/import_export/services/transaction_service.dart';
import 'package:get/get.dart';

class TransactionController extends GetxController {
  // Lấy lịch sử giao dịch (Sử dụng Generator Stream bất đồng bộ có độ trễ để tự động reload mỗi 5s)
  Stream<List<InventoryTransaction>> get transactionHistory async* {
    while (true) {
      final list = await TransactionService.getTransactions();
      yield list;
      await Future.delayed(const Duration(seconds: 10));
    }
  }

  // State quản lý phản hồi nhanh cho Phân tích / Kho hàng
  final RxList<InventoryTransaction> transactions = <InventoryTransaction>[].obs;
  final RxBool isLoading = false.obs;
  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    fetchTransactions();
    // Tự động làm mới dữ liệu sau mỗi 10 giây
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => fetchTransactions(isSilent: true));
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }

  Future<void> fetchTransactions({bool isSilent = false}) async {
    if (isLoading.value && !isSilent) return;
    if (!isSilent) isLoading.value = true;
    try {
      final list = await TransactionService.getTransactions();
      transactions.assignAll(list);
    } catch (e) {
      print("Lỗi getTransactions: $e");
    } finally {
      isLoading.value = false;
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
      // Cập nhật lại danh sách nhanh
      fetchTransactions(isSilent: true);
    } catch (e) {
      print("Lỗi processStockChange: $e");
      rethrow;
    }
  }

  // Xóa giao dịch kho
  Future<bool> deleteTransaction(String id) async {
    final success = await TransactionService.deleteTransaction(id);
    if (success) {
      fetchTransactions(isSilent: true);
    }
    return success;
  }
}