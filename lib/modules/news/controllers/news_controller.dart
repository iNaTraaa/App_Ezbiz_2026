import 'package:get/get.dart';
import '../models/news_model.dart';
import '../services/news_service.dart';

class NewsController extends GetxController {
  final NewsService _newsService = NewsService();

  // 1. Danh sách gốc (Master data) - Không thay đổi sau khi tải về
  List<NewsModel> _allNews = [];

  // Các biến trạng thái (Observable)
  var newsList = <NewsModel>[].obs;
  var isLoading = true.obs;

  // 3. Biến lưu danh mục đang chọn (Mặc định là 'Tất cả')
  var selectedCategory = "Tất cả".obs;

  @override
  void onInit() {
    super.onInit();
    fetchNews(); // Tự động gọi tin tức khi mở trang
  }

  void fetchNews() async {
    try {
      isLoading(true);
      // Gọi API lấy toàn bộ tin
      var news = await _newsService.fetchTaxNews();

      // Lưu vào danh sách gốc
      _allNews = news;

      // Ban đầu gán danh sách hiển thị = danh sách gốc
      newsList.assignAll(_allNews);
    } catch (e) {
      print("Lỗi tải tin tức: $e");
    } finally {
      isLoading(false);
    }
  }

  // 4. Hàm lọc tin tức theo danh mục
  void filterNews(String category) {
    selectedCategory.value = category; // Cập nhật nút đang chọn

    if (category == "Tất cả") {
      // Nếu chọn Tất cả -> Hiển thị lại danh sách gốc
      newsList.assignAll(_allNews);
    } else {
      // Nếu chọn loại khác -> Lọc từ danh sách gốc ra
      var filtered = _allNews.where((news) => news.source == category).toList();
      newsList.assignAll(filtered);
    }
  }
}