import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../controllers/news_controller.dart';
import 'news_detail_page.dart';

class NewsPage extends StatelessWidget {
  const NewsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Khởi tạo Controller
    final NewsController controller = Get.put(NewsController());

    // Danh sách các tab menu (Phải khớp tên với source trong NewsService)
    final List<String> categories = [
      "Tất cả",
      "Kinh doanh",
      "Tài chính",
      "Doanh nghiệp",
      "Mua sắm"
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Màu nền nhẹ
      appBar: AppBar(
        title: const Text(
          "Tin tức & Pháp luật",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Column(
        children: [
          // 1. THANH MENU NGANG (Filter Bar)
          Container(
            height: 60,
            color: Colors.white,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final category = categories[index];

                // Dùng Obx để đổi màu nút khi được chọn
                return Obx(() {
                  bool isSelected = controller.selectedCategory.value == category;
                  return GestureDetector(
                    onTap: () => controller.filterNews(category),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.blue : Colors.grey.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: isSelected ? null : Border.all(color: Colors.grey.withOpacity(0.3)),
                      ),
                      child: Center(
                        child: Text(
                          category,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  );
                });
              },
            ),
          ),

          // 2. DANH SÁCH TIN TỨC (Dùng Expanded để chiếm phần còn lại)
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value) {
                return const Center(child: CircularProgressIndicator());
              }

              if (controller.newsList.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(Icons.newspaper, size: 50, color: Colors.grey),
                      SizedBox(height: 10),
                      Text("Không có tin tức nào trong mục này.", style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async => controller.fetchNews(),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: controller.newsList.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final news = controller.newsList[index];
                    return _buildNewsCard(news);
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // 1. Hàm phụ để chọn màu dựa trên tên nhãn (Để bên ngoài hoặc bên trên hàm _buildNewsCard)
  Color _getSourceColor(String source) {
    switch (source) {
      case 'Kinh doanh':
        return Colors.red;
      case 'Tài chính':
        return Colors.green;
      case 'Doanh nghiệp':
        return Colors.blue;
      case 'Mua sắm':
        return Colors.purple;
      default:
        return Colors.blueAccent; // Màu mặc định nếu không khớp
    }
  }

// 2. Widget hiển thị thẻ tin tức đã sửa
  Widget _buildNewsCard(news) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Nguồn tin + Ngày tháng
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  // SỬA: Dùng hàm lấy màu động + làm mờ nền
                  color: _getSourceColor(news.source).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  news.source,
                  style: TextStyle(
                    // SỬA: Dùng hàm lấy màu động cho chữ
                    color: _getSourceColor(news.source),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                DateFormat('dd/MM/yyyy').format(news.date),
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Tiêu đề
          Text(
            news.title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),

          // Nội dung tóm tắt
          Text(
            news.summary,
            style: const TextStyle(fontSize: 14, color: Colors.black54),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),

          const SizedBox(height: 12),

          // Nút xem chi tiết (Đã có logic chuyển trang)
          GestureDetector(
            onTap: () {
              // Chuyển trang và truyền bài viết vào
              Get.to(() => NewsDetailPage(news: news));
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              // Lưu ý: Đã xóa 'const' ở đây vì có thể chỉnh sửa sau này
              children: const [
                Text(
                  "Xem chi tiết",
                  style: TextStyle(
                    color: Colors.blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(width: 4),
                Icon(Icons.arrow_forward, size: 16, color: Colors.blue),
              ],
            ),
          ),
        ],
      ),
    );
  }
}