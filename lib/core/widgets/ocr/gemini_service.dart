import 'dart:convert';
import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:ezbiz/core/utils/ocr_result_model.dart';
import 'package:http/http.dart' as http;

class GeminiOcrService {
  // static final String _apiKey = dotenv.get('API_GEMINI');
  static final String _cKey = dotenv.get('KEY_CKEY');

  Future<List<OcrProductResult>> scanInvoiceWithGemini(File imageFile) async {
    try {
      /*
      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: _apiKey,
      );

      final imageBytes = await imageFile.readAsBytes();

      final prompt = TextPart("""
        Hãy đóng vai một chuyên gia kiểm kho. Hãy đọc ảnh hóa đơn này và trích xuất TOÀN BỘ danh sách sản phẩm.
        Yêu cầu trả về định dạng JSON duy nhất như sau:
        [
          {"name": "tên sản phẩm", "quantity": 10, "price": 5000, "sku": "mã vạch nếu có"},
          ...
        ]
        Lưu ý quan trọng: 
        - Chỉ trả về chuỗi JSON, không giải thích gì thêm.
        - Nếu không thấy giá hoặc SKU, hãy để là 0 hoặc "".
        - Tự động loại bỏ các dòng tiêu đề, ghi chú rác hoặc thông tin không phải hàng hóa.
        - Gộp đúng số lượng với tên sản phẩm tương ứng dù chúng nằm xa nhau.
      """);

      final response = await model.generateContent([
        Content.multi([prompt, DataPart('image/jpeg', imageBytes)])
      ]);

      final text = response.text;
      */

      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);

      const promptText = """
        Hãy đóng vai một chuyên gia kiểm kho. Hãy đọc ảnh hóa đơn này và trích xuất TOÀN BỘ danh sách sản phẩm.
        Yêu cầu trả về định dạng JSON duy nhất như sau:
        [
          {"name": "tên sản phẩm", "quantity": 10, "price": 5000, "sku": "mã vạch nếu có"},
          ...
        ]
        Lưu ý quan trọng: 
        - Chỉ trả về chuỗi JSON, không giải thích gì thêm.
        - Nếu không thấy giá hoặc SKU, hãy để là 0 hoặc "".
        - Tự động loại bỏ các dòng tiêu đề, ghi chú rác hoặc thông tin không phải hàng hóa.
        - Gộp đúng số lượng với tên sản phẩm tương ứng dù chúng nằm xa nhau.
      """;

      final response = await http.post(
        Uri.parse('https://api.xah.io/v1/chat/completions'),
        headers: {
          'Authorization': 'Bearer $_cKey',
          'Content-Type': 'application/json; charset=utf-8',
        },
        body: jsonEncode({
          'model': 'levuphong2909/gemini-3.5-flash-high',
          'messages': [
            {
              'role': 'user',
              'content': [
                {
                  'type': 'text',
                  'text': promptText,
                },
                {
                  'type': 'image_url',
                  'image_url': {
                    'url': 'data:image/jpeg;base64,$base64Image',
                  },
                },
              ],
            },
          ],
        }),
      );

      if (response.statusCode != 200) {
        print("Lỗi API (${response.statusCode}): ${response.body}");
        return [];
      }

      final responseData = jsonDecode(utf8.decode(response.bodyBytes));
      final text = responseData['choices'][0]['message']['content'] as String?;
      if (text == null) return [];

      // Làm sạch chuỗi JSON phòng trường hợp AI trả về markdown ```json ... ```
      final cleanJson =
          text.replaceAll('```json', '').replaceAll('```', '').trim();
      final List<dynamic> decoded = jsonDecode(cleanJson);

      return decoded
          .map((item) => OcrProductResult(
                name: item['name'] ?? "",
                quantity: (item['quantity'] ?? 1).toInt(),
                price: (item['price'] ?? 0).toDouble(),
                sku: item['sku'] ?? "",
              ))
          .toList();
    } catch (e) {
      print("Lỗi: $e");
      return [];
    }
  }

  void dispose() {}
}
