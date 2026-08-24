import 'package:get/get.dart';
import '../models/fnb_performance_model.dart';
import '../models/fnb_chart_model.dart';
import '../services/fnb_analysis_service.dart';

class FnbAnalysisController extends GetxController {
  final FnbAnalysisService _service = FnbAnalysisService();

  final Rxn<FnbPerformanceModel> performance = Rxn<FnbPerformanceModel>();
  final Rxn<FnbChartsModel> charts = Rxn<FnbChartsModel>();
  final RxBool isLoading = false.obs;
  
  // Bộ lọc biểu đồ doanh thu & xếp hạng món ăn hiện tại ("Hôm nay", "7 ngày", "30 ngày", "Năm nay")
  final RxString selectedFilter = "30 ngày".obs;

  @override
  void onInit() {
    super.onInit();
    loadAnalysisData();
  }

  Future<void> loadAnalysisData() async {
    isLoading.value = true;
    try {
      final perfData = await _service.fetchPerformance();
      final chartData = await _service.fetchCharts();
      if (perfData != null) performance.value = perfData;
      if (chartData != null) charts.value = chartData;
    } finally {
      isLoading.value = false;
    }
  }

  // Tiện ích lấy danh sách doanh thu theo bộ lọc đang chọn
  List<FnbChartPoint> get activeRevenuePoints {
    if (charts.value == null) return [];
    return charts.value!.revenueCharts[selectedFilter.value] ?? [];
  }

  // Tiện ích lấy danh sách top món ăn theo bộ lọc đang chọn
  List<FnbFoodRankingItem> get activeFoodRankings {
    if (charts.value == null) return [];
    return charts.value!.foodRankings[selectedFilter.value] ?? [];
  }

  // Kích hoạt đồng bộ hóa thủ công
  Future<void> syncData() async {
    isLoading.value = true;
    final success = await _service.triggerSync();
    if (success) {
      Get.snackbar("Đồng bộ", "Yêu cầu đồng bộ dữ liệu F&B đã được gửi!");
      // Chờ 1 giây rồi tải lại dữ liệu mới nhất
      await Future.delayed(const Duration(seconds: 1));
      await loadAnalysisData();
    } else {
      Get.snackbar("Lỗi", "Gửi yêu cầu đồng bộ thất bại");
    }
    isLoading.value = false;
  }
}
