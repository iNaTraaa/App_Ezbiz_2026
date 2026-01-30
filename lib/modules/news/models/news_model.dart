class NewsModel {
  final String id;
  final String title;
  final String summary;
  final String content;
  final String source; // Nguồn (Vd: Thư viện pháp luật, Tổng cục thuế)
  final DateTime date;
  final String? imageUrl;

  NewsModel({
    required this.id,
    required this.title,
    required this.summary,
    required this.content,
    required this.source,
    required this.date,
    this.imageUrl,
  });

  // Factory để parse JSON từ API sau này
  factory NewsModel.fromJson(Map<String, dynamic> json) {
    return NewsModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      summary: json['summary'] ?? '',
      content: json['content'] ?? '',
      source: json['source'] ?? 'Luật Việt Nam',
      date: DateTime.parse(json['date'] ?? DateTime.now().toIso8601String()),
      imageUrl: json['imageUrl'],
    );
  }
}