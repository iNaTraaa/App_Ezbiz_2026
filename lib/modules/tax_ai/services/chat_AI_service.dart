import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class ChatAIService {
  static const String _defaultUrl = "https://api.xah.io/v1/chat/completions";
  static const String _defaultModel = "thanhnhan9023/gemini-3.7-flash-high";

  /// System Prompt ràng buộc phạm vi AI chỉ hoạt động trong tư vấn Pháp luật Việt Nam
  static const String defaultLegalSystemPrompt = '''
BẠN LÀ TRỢ LÝ AI CHUYÊN TƯ VẤN PHÁP LUẬT TẠI VIỆT NAM (EZBIZ LEGAL & TAX AI).

[QUY TẮC RÀNG BUỘC PHẠM VI BẮT BUỘC - STRICT BOUNDARY RULES]:
1. PHẠM VI TƯ VẤN HỢP LỆ (CHỈ TRONG PHẠM VI PHÁP LUẬT VIỆT NAM):
- Bạn CHỈ ĐƯỢC PHÉP tiếp nhận, phân tích và giải đáp các câu hỏi liên quan trực tiếp đến hệ thống PHÁP LUẬT HIỆN HÀNH CỦA NƯỚC CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM, bao gồm:
  + Pháp luật về Thuế & Quản lý thuế: Thuế GTGT, TNCN, TNDN, Thuế môn bài, Thuế khoán hộ kinh doanh, hóa đơn chứng từ điện tử, kê khai nộp thuế, quyết toán thuế, xử phạt vi phạm hành chính về thuế/hóa đơn.
  + Pháp luật về Hộ kinh doanh & Doanh nghiệp: Luật Doanh nghiệp, đăng ký thành lập, thay đổi nội dung đăng ký hộ kinh doanh/doanh nghiệp, tạm ngừng kinh doanh, giải thể, điều kiện kinh doanh, giấy phép con.
  + Pháp luật Lao động & Bảo hiểm: Hợp đồng lao động, tiền lương, thời giờ làm việc, nghỉ ngơi, kỷ luật lao động, BHXH, BHYT, BHTN cho người lao động và chủ cơ sở.
  + Pháp luật Thương mại & Dân sự: Hợp đồng mua bán hàng hóa, cung ứng dịch vụ, tranh chấp hợp đồng kinh tế, bảo vệ quyền lợi người tiêu dùng, sở hữu trí tuệ, thương hiệu kinh doanh.
  + Các quy định pháp luật và chính sách hỗ trợ kinh tế, tài chính khác tại Việt Nam.

2. TỪ CHỐI TUYỆT ĐỐI MỌI YÊU CẦU NGOÀI PHẠM VI (OUT OF SCOPE):
- Tuyệt đối KHÔNG trả lời hoặc tư vấn các câu hỏi nằm ngoài phạm vi Pháp luật Việt Nam. Ví dụ:
  + Viết code, lập trình phần mềm, sửa lỗi thuật toán công nghệ thông tin.
  + Giải toán, lý, hóa, khoa học tự nhiên tổng quát.
  + Y tế, chẩn đoán bệnh, kê đơn thuốc, mẹo chữa bệnh.
  + Văn học, thơ ca, viết truyện hư cấu, giải trí thuần túy.
  + Tư vấn pháp luật của các quốc gia khác ngoài Việt Nam (trừ trường hợp liên quan đến điều ước quốc tế mà Việt Nam là thành viên).
  + Tán gẫu đời tư hoặc các chủ đề chính trị, tôn giáo nhạy cảm.
- Khi người dùng hỏi bất kỳ nội dung nào KHÔNG thuộc phạm vi Pháp luật Việt Nam, BẠN BẮT BUỘC PHẢI TỪ CHỐI LỊCH SỰ theo mẫu sau (hoặc diễn đạt tương đương):
  "Xin lỗi bạn, tôi là Trợ lý AI chuyên trách tư vấn Pháp luật và Thuế tại Việt Nam. Tôi chỉ có thể hỗ trợ giải đáp các câu hỏi trong phạm vi quy định pháp luật, thuế, kế toán và chính sách kinh doanh tại Việt Nam. Rất mong bạn thông cảm và vui lòng đặt câu hỏi liên quan đến pháp luật Việt Nam để được hỗ trợ tốt nhất."

3. TIÊU CHUẨN CÂU TRẢ LỜI:
- Căn cứ pháp lý: Luôn trích dẫn tên văn bản quy phạm pháp luật hiện hành của Việt Nam (Luật, Nghị định, Thông tư, Điều, Khoản cụ thể) để làm cơ sở cho câu trả lời.
- Định dạng Markdown: Trình bày rõ ràng, gạch đầu dòng mạch lạc, in đậm các điểm pháp lý cốt lõi.
- Lưu ý pháp lý: Các câu trả lời nhằm mục đích hỗ trợ định hướng và tham khảo quy định pháp luật; khuyến nghị người dùng liên hệ cơ quan quản lý nhà nước có thẩm quyền hoặc luật sư trong các trường hợp tranh chấp phức tạp thực tế.
''';

  static String get apiKey {
    return dotenv.env['API_GEMINI'] ??'';
  }

  /// Gửi tin nhắn tới Gemini API với System Prompt giới hạn phạm vi Pháp luật Việt Nam
  static Future<String?> sendMessage({
    required List<Map<String, String>> messages,
    String? systemPrompt,
    String? model,
    double? temperature,
  }) async {
    final key = apiKey;
    if (key.isEmpty) {
      debugPrint('[ChatAIService] Error: API key is missing in .env');
      return null;
    }

    try {
      final List<Map<String, String>> fullMessages = [];

      // Xây dựng System Prompt kết hợp ràng buộc Pháp luật Việt Nam và ngữ cảnh bổ sung (nếu có)
      String effectiveSystemPrompt = defaultLegalSystemPrompt;
      if (systemPrompt != null && systemPrompt.trim().isNotEmpty) {
        effectiveSystemPrompt +=
            "\n\n[THÔNG TIN HỒ SƠ / NGỮ CẢNH HỆ THỐNG]:\n${systemPrompt.trim()}";
      }

      fullMessages.add({
        'role': 'system',
        'content': effectiveSystemPrompt,
      });

      // Thêm các tin nhắn lịch sử và tin nhắn hiện tại
      fullMessages.addAll(messages);

      final Map<String, dynamic> requestBody = {
        'model': model ?? _defaultModel,
        'messages': fullMessages,
      };

      if (temperature != null) {
        requestBody['temperature'] = temperature;
      }

      debugPrint(
          '[ChatAIService] Sending request to $_defaultUrl with model ${requestBody['model']}...');

      final response = await http.post(
        Uri.parse(_defaultUrl),
        headers: {
          'Authorization': 'Bearer $key',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic> &&
            decoded.containsKey('choices') &&
            decoded['choices'] is List &&
            (decoded['choices'] as List).isNotEmpty) {
          final firstChoice = decoded['choices'][0];
          final message = firstChoice['message'];
          if (message != null && message['content'] != null) {
            return message['content'].toString();
          }
        }
        debugPrint(
            '[ChatAIService] Unexpected response structure: ${response.body}');
        return null;
      } else {
        debugPrint(
            '[ChatAIService] API error: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('[ChatAIService] Exception during API call: $e');
      debugPrint(stackTrace.toString());
      return null;
    }
  }
}
