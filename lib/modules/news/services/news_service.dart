import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import '../models/news_model.dart';
import 'dart:io';
import 'dart:convert';

class NewsService {
  // 1. Định nghĩa danh sách các nguồn tin và nhãn hiển thị
  final List<Map<String, String>> rssSources = [
    {
      'name': 'Kinh doanh',
      'url': 'https://tuoitre.vn/rss/kinh-doanh.rss'
    },
    {
      'name': 'Tài chính',
      'url': 'https://tuoitre.vn/rss/tai-chinh.rss'
    },
    {
      'name': 'Doanh nghiệp',
      'url': 'https://tuoitre.vn/rss/doanh-nghiep.rss'
    },
    {
      'name': 'Mua sắm',
      'url': 'https://tuoitre.vn/rss/mua-sam.rss'
    },
  ];

  Future<List<NewsModel>> fetchTaxNews() async {
    List<NewsModel> allNews = [];

    // 2. Tạo danh sách các tác vụ chạy song song (để tải nhanh hơn)
    List<Future<List<NewsModel>>> futures = rssSources.map((source) {
      return _fetchNewsFromUrl(source['url']!, source['name']!);
    }).toList();

    // Chờ tất cả các link tải xong
    final results = await Future.wait(futures);

    // Gộp tất cả kết quả lại thành 1 list duy nhất
    for (var newsList in results) {
      allNews.addAll(newsList);
    }

    // (Tùy chọn) Sắp xếp lại tin tức theo thời gian mới nhất lên đầu
    // Vì khi gộp 4 nguồn, thời gian có thể bị lộn xộn
    // allNews.sort((a, b) => b.date.compareTo(a.date));

    return allNews;
  }

  // 3. Hàm xử lý riêng cho từng Link RSS
  Future<List<NewsModel>> _fetchNewsFromUrl(String url, String sourceName) async {
    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final document = XmlDocument.parse(utf8.decode(response.bodyBytes));
        final items = document.findAllElements('item');

        return items.map((element) {
          final title = element.findElements('title').first.innerText;
          final rawSummary = element.findElements('description').first.innerText;
          final link = element.findElements('link').first.innerText;

          // Xử lý ngày tháng (PubDate trong RSS)
          String pubDateStr = element.findElements('pubDate').first.innerText;
          // Format chuẩn của RSS thường là: "Thu, 30 Jan 2026 08:00:00 GMT"
          // Ta cần parse nó ra DateTime. Nếu lỗi thì lấy giờ hiện tại.
          DateTime date;
          try {
            // Tuổi Trẻ dùng chuẩn RFC822/1123
            date = HttpDate.parse(pubDateStr);
          } catch (e) {
            date = DateTime.now();
          }

          // Lọc bỏ thẻ HTML trong summary để lấy text sạch
          final summary = rawSummary.replaceAll(RegExp(r'<[^>]*>'), '').trim();

          // Trích xuất ảnh từ description (nếu muốn hiển thị ảnh thumbnail)
          String? imageUrl;
          final imgRegex = RegExp(r'src="([^"]+)"');
          final match = imgRegex.firstMatch(rawSummary);
          if (match != null) {
            imageUrl = match.group(1);
          }

          return NewsModel(
            id: link,
            title: title,
            summary: summary,
            content: link, // Lưu link để WebView mở
            source: sourceName, // <--- GẮN NHÃN TẠI ĐÂY (VD: Tài chính, Mua sắm...)
            date: date,
            imageUrl: imageUrl,
          );
        }).toList();
      }
    } catch (e) {
      print("Lỗi tải nguồn $sourceName: $e");
    }
    // Nếu lỗi thì trả về list rỗng để không ảnh hưởng các nguồn khác
    return [];
  }
}