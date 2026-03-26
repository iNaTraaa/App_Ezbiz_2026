import 'dart:convert';
import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:ezbiz/core/utils/ocr_result_model.dart'; // Đảm bảo đúng path model của bạn

class GeminiOcrService {
  // 1. Lấy API Key tại: https://aistudio.google.com/
  static const String _apiKey = "AIzaSyAEP71iVru9K2G5UfnsvK3x7c_KbU62uTc";

  Future<List<OcrProductResult>> scanInvoiceWithGemini(File imageFile) async {
    try {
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
      print("Gemini Error: $e");
      return [];
    }
  }

  // Giữ lại hàm này để file StockTransactionPage không bị báo lỗi undefined
  void dispose() {}
}
