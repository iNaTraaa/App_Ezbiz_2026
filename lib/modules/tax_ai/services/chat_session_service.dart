import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';

class ChatSessionService {
  // Lấy headers kèm Bearer JWT Token
  static Future<Map<String, String>> getHeaders() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty)
        "Authorization": "Bearer $jwtToken",
    };
  }

  // Lấy danh sách phiên trò chuyện của người dùng
  static Future<List<Map<String, dynamic>>> loadSessions() async {
    try {
      final headers = await getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/chat/sessions"),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return list
            .map((item) => {
                  'id': item['id'].toString(),
                  'title': (item['title'] ?? 'Cuộc trò chuyện mới').toString(),
                  'updatedAt': item['updatedAt'],
                })
            .toList();
      }
    } catch (e) {
      debugPrint("[ChatSessionService] Lỗi tải danh sách session: $e");
    }
    return [];
  }

  // Lấy danh sách tin nhắn của một phiên chat
  static Future<List<Map<String, dynamic>>> loadMessages(String sessionId) async {
    try {
      final headers = await getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/chat/sessions/$sessionId/messages"),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return list
            .map((item) => {
                  'text': item['text'] ?? '',
                  'isUser': item['isUser'] ?? false,
                  'time': item['timestamp'] ?? '',
                  'status': 'done',
                  'intent': item['intent'],
                })
            .where((msg) => msg['intent'] != 'ERROR_NOTIFY')
            .toList();
      }
    } catch (e) {
      debugPrint("[ChatSessionService] Lỗi tải tin nhắn: $e");
    }
    return [];
  }

  // Lưu tin nhắn lên backend
  static Future<String?> saveMessage({
    required String sessionId,
    required String text,
    required bool isUser,
    String? intent,
  }) async {
    try {
      final headers = await getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/chat/sessions/$sessionId/messages"),
        headers: headers,
        body: jsonEncode({
          'text': text,
          'isUser': isUser,
          'isHidden': 0,
          'intent': intent,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['message_id'] as String?;
      }
    } catch (e) {
      debugPrint("[ChatSessionService] Lỗi lưu tin nhắn: $e");
    }
    return null;
  }

  // Cập nhật tiêu đề session
  static Future<bool> updateSessionTitle({
    required String sessionId,
    required String title,
  }) async {
    try {
      final headers = await getHeaders();
      final response = await http.put(
        Uri.parse(
          "${AppConfig.baseUrl}/api/chat/sessions/$sessionId?title=${Uri.encodeComponent(title)}",
        ),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("[ChatSessionService] Lỗi cập nhật tiêu đề: $e");
      return false;
    }
  }

  // Tạo một session mới
  static Future<Map<String, dynamic>?> createNewSession() async {
    try {
      final headers = await getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/chat/sessions"),
        headers: headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint("[ChatSessionService] Lỗi tạo session mới: $e");
    }
    return null;
  }

  // Xóa mềm một session
  static Future<bool> deleteSession(String sessionId) async {
    try {
      final headers = await getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/chat/sessions/$sessionId"),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("[ChatSessionService] Lỗi xóa session: $e");
      return false;
    }
  }

  // Ẩn tin nhắn (Soft Delete) khi hủy request
  static Future<void> hideMessage({
    required String sessionId,
    required String messageId,
  }) async {
    try {
      final headers = await getHeaders();
      await http.put(
        Uri.parse(
          "${AppConfig.baseUrl}/api/chat/sessions/$sessionId/messages/$messageId/hide",
        ),
        headers: headers,
      );
    } catch (e) {
      debugPrint("[ChatSessionService] Lỗi ẩn tin nhắn: $e");
    }
  }

  // Tải hồ sơ HKD để cung cấp ngữ cảnh cho AI
  static Future<String> loadUserProfile() async {
    try {
      final headers = await getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/ai-profile"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data.containsKey('ai_profile')) {
          final rawProfile = data['ai_profile'];
          if (rawProfile is Map) {
            return json.encode(rawProfile);
          } else {
            return rawProfile.toString();
          }
        }
      }
    } catch (e) {
      debugPrint("[ChatSessionService] Lỗi load user profile: $e");
    }
    return "";
  }
}

