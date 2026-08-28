import 'package:get/get.dart';
import '../models/predict_tax_model.dart';
import '../services/predict_tax_service.dart';

class PredictTaxController extends GetxController {
  final Rxn<PredictTaxModel> predictTax = Rxn<PredictTaxModel>();
  final RxBool isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchTaxData();
  }

  Future<void> fetchTaxData() async {
    isLoading.value = true;
    try {
      final data = await PredictTaxService.fetchPredictTax();
      if (data != null) {
        predictTax.value = data;
      }
    } catch (e) {
      print("Lỗi fetchTaxData trong controller: $e");
    } finally {
      isLoading.value = false;
    }
  }
}

