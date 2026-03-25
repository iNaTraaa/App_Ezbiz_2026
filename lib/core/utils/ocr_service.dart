import 'dart:io';
import 'dart:ui' as ui; // Nhớ có cái này
import 'package:flutter/material.dart';
import 'package:croppy/croppy.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../utils/ocr_result_model.dart';

class OcrService {
  final _picker = ImagePicker();
  final _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

  Future<List<OcrProductResult>> scanStructuredInvoice(
      {required BuildContext context, required ImageSource source}) async {
    try {
      final XFile? photo = await _picker.pickImage(source: source);
      if (photo == null) return [];

      // 1. Cắt ảnh bằng Material Cropper (Giao diện Android cực mượt)
      final File? croppedFile =
          await _cropImageWithCroppy(context, File(photo.path));
      if (croppedFile == null) return [];

      // 2. Nhận diện văn bản
      final inputImage = InputImage.fromFilePath(croppedFile.path);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);

      // Log để kiểm tra trong Console
      print("--- DỮ LIỆU QUÉT ĐƯỢC ---");
      print(recognizedText.text);

      return _parseTableData(recognizedText);
    } catch (e) {
      print("Lỗi OCR Service: $e");
      return [];
    }
  }

  // --- HÀM ĐÃ SỬA LỖI TẠI ĐÂY ---
  Future<File?> _cropImageWithCroppy(
      BuildContext context, File imageFile) async {
    final result = await showMaterialImageCropper(
      context,
      imageProvider: FileImage(imageFile),
    );

    if (result != null) {
      try {
        // 1. Lấy UI Image từ kết quả
        final ui.Image croppedUiImage = result.uiImage;

        // 2. Chuyển đổi sang ByteData định dạng PNG
        final byteData =
            await croppedUiImage.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) return null;

        // 3. Chuyển sang Uint8List
        final Uint8List bytes = byteData.buffer.asUint8List();

        // 4. Tạo đường dẫn file mới
        final tempDir = await getTemporaryDirectory();
        final String filePath =
            '${tempDir.path}/ocr_safe_${DateTime.now().millisecondsSinceEpoch}.png';
        final File file = File(filePath);

        // 5. Ghi file và ĐỢI hệ thống xác nhận ghi xong (flush: true)
        await file.writeAsBytes(bytes, flush: true);

        // 6. Nghỉ 150ms để hệ điều hành giải phóng "file handle"
        await Future.delayed(const Duration(milliseconds: 150));

        if (await file.exists() && await file.length() > 0) {
          print("✅ File đã sẵn sàng: ${file.path}");
          return file;
        }
      } catch (e) {
        print("❌ Lỗi xử lý ảnh an toàn: $e");
      }
    }
    return null;
  }

  // Thuật toán parse dữ liệu (Giữ nguyên của bạn)
  List<OcrProductResult> _parseTableData(RecognizedText recognizedText) {
    // 1. Lấy tất cả các dòng và chuẩn hóa ngay từ đầu
    List<String> rawLines = [];
    for (TextBlock block in recognizedText.blocks) {
      for (TextLine line in block.lines) {
        rawLines.add(line.text.trim());
      }
    }

    // Log để bạn debug: Xem AI thực sự nhìn thấy gì và thứ tự ra sao
    print("--- AI DATA FLOW ---");
    for (int i = 0; i < rawLines.length; i++) {
      print("Line $i: ${rawLines[i]}");
    }

    String name = "";
    String sku = "";
    int qty = 0;
    double price = 0;

    // Từ khóa chuẩn hóa (không dấu)
    final nameKeys = [
      "ten hang",
      "hang hoa",
      "dich vu",
      "san pham",
      "ten don vi"
    ];
    final skuKeys = ["ma vach", "sku", "barcode", "ma hang"];
    final qtyKeys = ["so luong", "so lrong", "sl", "qty", "so luong"];
    final priceKeys = ["don gia", "gia ban", "gia", "don gia"];

    for (int i = 0; i < rawLines.length; i++) {
      String currentText = _removeDiacritics(rawLines[i].toLowerCase());

      // --- TÌM TÊN HÀNG ---
      if (nameKeys.any((key) => currentText.contains(key))) {
        // Tìm trong 2 dòng kế tiếp, dòng nào có chữ thì lấy
        for (int j = 1; j <= 2; j++) {
          if (i + j < rawLines.length && rawLines[i + j].length > 2) {
            name = rawLines[i + j];
            break;
          }
        }
      }

      // --- TÌM MÃ VẠCH ---
      if (skuKeys.any((key) => currentText.contains(key))) {
        if (i + 1 < rawLines.length) {
          sku = rawLines[i + 1].replaceAll(RegExp(r'\s+'), '');
        }
      }

      // --- TÌM SỐ LƯỢNG ---
      if (qtyKeys.any((key) => currentText.contains(key))) {
        // Quét trong 2 dòng kế tiếp để tìm con số
        for (int j = 1; j <= 2; j++) {
          if (i + j < rawLines.length) {
            String potentialQty = rawLines[i + j].replaceAll(RegExp(r'\D'), '');
            if (potentialQty.isNotEmpty) {
              qty = int.tryParse(potentialQty) ?? 0;
              if (qty > 0) break;
            }
          }
        }
      }

      // --- TÌM ĐƠN GIÁ ---
      if (priceKeys.any((key) => currentText.contains(key))) {
        for (int j = 1; j <= 2; j++) {
          if (i + j < rawLines.length) {
            String potentialPrice =
                rawLines[i + j].replaceAll(RegExp(r'[^\d]'), '');
            if (potentialPrice.isNotEmpty) {
              price = double.tryParse(potentialPrice) ?? 0;
              if (price > 0) break;
            }
          }
        }
      }
    }

    // Kiểm tra kết quả cuối cùng
    if (name.isNotEmpty && qty > 0) {
      print("✅ KẾT QUẢ: $name - SL: $qty - SKU: $sku");
      return [
        OcrProductResult(
          name: name,
          sku: sku.isNotEmpty ? sku : "AI_${name.hashCode.abs()}",
          quantity: qty,
          price: price,
        )
      ];
    }

    print("❌ THẤT BẠI: Dữ liệu không đủ hoặc sai thứ tự.");
    return [];
  }

  // Hàm phụ trợ: Chuyển tiếng Việt có dấu thành không dấu
  String _removeDiacritics(String str) {
    var withDia =
        'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ';
    var withoutDia =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    for (int i = 0; i < withDia.length; i++) {
      str = str.replaceAll(withDia[i], withoutDia[i]);
    }
    return str;
  }

  void dispose() => _textRecognizer.close();
}
