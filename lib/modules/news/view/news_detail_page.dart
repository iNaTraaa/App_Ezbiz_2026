import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart'; // Import thư viện
import '../models/news_model.dart';

class NewsDetailPage extends StatefulWidget {
  final NewsModel news;

  const NewsDetailPage({super.key, required this.news});

  @override
  State<NewsDetailPage> createState() => _NewsDetailPageState();
}

class _NewsDetailPageState extends State<NewsDetailPage> {
  late final WebViewController _controller;
  bool isLoading = true; // Biến để hiện vòng xoay khi web chưa tải xong

  @override
  void initState() {
    super.initState();

    // Khởi tạo trình duyệt
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            // Khi bắt đầu tải trang
            setState(() {
              isLoading = true;
            });
          },
          onPageFinished: (String url) {
            // Khi tải xong
            setState(() {
              isLoading = false;
            });
          },
          onWebResourceError: (WebResourceError error) {},
        ),
      )
    // Load đường link từ bài báo (Trong code RSS bạn đã gán link vào id hoặc content)
    // Lưu ý: Ở bước parse RSS, hãy đảm bảo news.id hoặc news.content chứa cái Link HTTP
      ..loadRequest(Uri.parse(widget.news.id));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.news.source, // Hiện tên nguồn (Vd: Tuổi Trẻ)
          style: const TextStyle(color: Colors.black, fontSize: 16),
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          // Nút reload trang nếu mạng lag
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _controller.reload();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // Widget hiển thị trang web
          WebViewWidget(controller: _controller),

          // Hiển thị vòng xoay khi đang tải
          if (isLoading)
            const Center(
              child: CircularProgressIndicator(color: Colors.orange),
            ),
        ],
      ),
    );
  }
}