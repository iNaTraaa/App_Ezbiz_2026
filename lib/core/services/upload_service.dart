import 'dart:convert';
import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class UploadService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty)
        "Authorization": "Bearer $jwtToken"
    };
  }

  // Nén và chuyển đổi ảnh sang định dạng WebP
  static Future<File?> _compressToWebP(File file) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final targetPath =
          '${tempDir.path}/${DateTime.now().millisecondsSinceEpoch}_compressed.webp';

      final XFile? result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        format: CompressFormat.webp,
        quality: 80,
        minWidth: 1080,
        minHeight: 1080,
      );

      return result != null ? File(result.path) : null;
    } catch (e) {
      print("Lỗi nén ảnh sang WebP: $e");
      return null;
    }
  }

  // Upload ảnh
  static Future<String?> uploadImage(File file) async {
    File? compressedFile;
    try {
      compressedFile = await _compressToWebP(file);
      final fileToUpload = compressedFile ?? file;

      final headers = await _getHeaders();
      final uri = Uri.parse("${AppConfig.baseUrl}/api/uploads");

      final request = http.MultipartRequest("POST", uri);
      request.headers.addAll(headers);

      final stream = http.ByteStream(fileToUpload.openRead());
      final length = await fileToUpload.length();
      final filename = fileToUpload.path.split(Platform.pathSeparator).last;

      final multipartFile = http.MultipartFile(
        'file',
        stream,
        length,
        filename: filename,
      );
      request.files.add(multipartFile);
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['imageUrl']
            as String?;
      }
    } catch (e) {
      print("Lỗi upload ảnh lên server: $e");
    } finally {
      if (compressedFile != null && await compressedFile.exists()) {
        try {
          await compressedFile.delete();
        } catch (_) {}
      }
    }
    return null;
  }
}
