import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class UploadService {
  static Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty) "Authorization": "Bearer $jwtToken"
    };
  }

  // Upload ảnh
  // Trả về đường dẫn tương đối dạng: "/static/uploads/filename.jpg"
  static Future<String?> uploadImage(File file) async {
    try {
      final headers = await _getHeaders();
      final uri = Uri.parse("${AppConfig.baseUrl}/api/uploads");
      
      final request = http.MultipartRequest("POST", uri);
      request.headers.addAll(headers);
      
      // Thêm file ảnh vào request
      final stream = http.ByteStream(file.openRead());
      final length = await file.length();
      final multipartFile = http.MultipartFile(
        'file', 
        stream, 
        length,
        filename: file.path.split('/').last,
      );
      request.files.add(multipartFile);
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['imageUrl'] as String?; // Trả về dạng: "/static/uploads/abc.jpg"
      }
    } catch (e) {
      print("Lỗi upload ảnh lên server: $e");
    }
    return null;
  }
}
