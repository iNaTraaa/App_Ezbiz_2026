import 'package:get/get.dart';
import 'package:ezbiz/modules/checkout/models/order_model.dart';
import 'package:ezbiz/modules/import_export/models/transaction_model.dart';
import 'package:ezbiz/modules/analysis/services/analysis_service.dart';

class AnalyticsMainController extends GetxController {
  var selectedFilter = "Hôm nay".obs;
  var isLoading = false.obs;
  
  var revenueOrders = <OrderModel>[].obs;
  var inventoryTransactions = <InventoryTransaction>[].obs;
  var rankedOrders = <OrderModel>[].obs;

  Map<String, dynamic>? _chartsData;

  @override
  void onInit() {
    super.onInit();
    loadChartsData();
  }

  Future<void> loadChartsData() async {
    isLoading.value = true;
    try {
      final data = await AnalysisService.getShopCharts();
      if (data != null) {
        _chartsData = data;
        updateActiveCharts();
      }
    } catch (e) {
      print("Lỗi tải dữ liệu biểu đồ phân tích: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void updateActiveCharts() {
    final data = _chartsData;
    if (data == null) return;

    final filter = selectedFilter.value;

    // Biểu đồ doanh thu
    final List<OrderModel> revList = [];
    final rawRevenue = data['revenue_charts']?[filter];
    if (rawRevenue != null && rawRevenue is List) {
      for (var item in rawRevenue) {
        final label = item['label'] as String;
        final value = (item['value'] as num).toDouble();
        revList.add(OrderModel(
          id: '',
          orderCode: '',
          customerId: '',
          totalAmount: value,
          status: 'completed',
          isPrinted: false,
          createdAt: _parseLabelToDateTime(label, filter),
          items: [],
        ));
      }
    }
    revenueOrders.value = revList;

    // Biểu đồ Nhập xuất kho
    final List<InventoryTransaction> invList = [];
    final rawInventory = data['inventory_charts']?[filter];
    if (rawInventory != null && rawInventory is Map) {
      if (rawInventory['import'] != null && rawInventory['import'] is List) {
        for (var item in rawInventory['import']) {
          final label = item['label'] as String;
          final value = (item['value'] as num).toDouble();
          invList.add(InventoryTransaction(
            id: '',
            productId: '',
            productName: '',
            quantity: 0,
            priceAtTime: 0,
            totalValue: value,
            type: 'import',
            timestamp: _parseLabelToDateTime(label, filter),
            note: '',
            stockAfter: 0,
          ));
        }
      }
      if (rawInventory['export'] != null && rawInventory['export'] is List) {
        for (var item in rawInventory['export']) {
          final label = item['label'] as String;
          final value = (item['value'] as num).toDouble();
          invList.add(InventoryTransaction(
            id: '',
            productId: '',
            productName: '',
            quantity: 0,
            priceAtTime: 0,
            totalValue: value,
            type: 'export',
            timestamp: _parseLabelToDateTime(label, filter),
            note: '',
            stockAfter: 0,
          ));
        }
      }
    }
    inventoryTransactions.value = invList;

    // Bảng xếp hạng sản phẩm
    final List<OrderModel> rankList = [];
    final rawRanking = data['product_rankings']?[filter];
    if (rawRanking != null && rawRanking is List) {
      for (var item in rawRanking) {
        final pId = item['productId'] as String;
        final pName = item['productName'] as String;
        final qty = item['totalQty'] as int;
        final revenue = (item['totalRevenue'] as num).toDouble();
        
        rankList.add(OrderModel(
          id: '',
          orderCode: '',
          customerId: '',
          totalAmount: revenue,
          status: 'completed',
          isPrinted: false,
          createdAt: DateTime.now(),
          items: [
            OrderItem(
              productId: pId,
              productName: pName,
              quantity: qty,
              price: qty > 0 ? (revenue / qty) : revenue,
            )
          ],
        ));
      }
    }
    rankedOrders.value = rankList;
  }

  void changeFilter(String newFilter) {
    selectedFilter.value = newFilter;
    updateActiveCharts();
  }

  DateTime _parseLabelToDateTime(String label, String filter) {
    final now = DateTime.now();
    try {
      if (filter == "Hôm nay") {
        final parts = label.split(":");
        final hour = int.parse(parts[0]);
        return DateTime(now.year, now.month, now.day, hour);
      } else if (filter == "7 ngày" || filter == "30 ngày") {
        final parts = label.split("/");
        final day = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        return DateTime(now.year, month, day);
      } else if (filter == "Năm nay") {
        final cleaned = label.replaceAll("Tháng", "").trim();
        final month = int.parse(cleaned);
        return DateTime(now.year, month, 15);
      }
    } catch (e) {
      print("Lỗi parse nhãn thời gian: $e");
    }
    return now;
  }
}
