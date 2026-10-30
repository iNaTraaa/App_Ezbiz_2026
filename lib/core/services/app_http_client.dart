import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';
import 'package:ezbiz/modules/auth/controllers/auth_controller.dart';

class AppHttpClient extends http.BaseClient {
  final http.Client _inner;

  AppHttpClient([http.Client? client]) : _inner = client ?? http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final streamedResponse = await _inner.send(request);

    // Kiểm tra các mã lỗi 403 hoặc 401
    if (streamedResponse.statusCode == 403 ||
        streamedResponse.statusCode == 401) {
      final bytes = await streamedResponse.stream.toBytes();

      try {
        final bodyString = utf8.decode(bytes);
        if (bodyString.isNotEmpty) {
          final dynamic decoded = jsonDecode(bodyString);
          _handleLockedResponse(streamedResponse.statusCode, decoded);
        }
      } catch (e) {
        debugPrint("[AppHttpClient] Parse response body error: $e");
      }

      return http.StreamedResponse(
        Stream.value(bytes),
        streamedResponse.statusCode,
        contentLength: bytes.length,
        request: streamedResponse.request,
        headers: streamedResponse.headers,
        isRedirect: streamedResponse.isRedirect,
        persistentConnection: streamedResponse.persistentConnection,
        reasonPhrase: streamedResponse.reasonPhrase,
      );
    }

    return streamedResponse;
  }

  void _handleLockedResponse(int statusCode, dynamic decoded) {

    String? backendMessage;
    if (decoded is Map) {
      backendMessage = (decoded['detail'])?.toString();
    } else if (decoded is String) {
      backendMessage = decoded;
    }

    final detailLower = backendMessage?.toLowerCase() ?? '';
    final bool isLocked = (statusCode == 403);

    if (isLocked) {
      final String displayMessage = (backendMessage != null &&
              backendMessage != 'ACCOUNT_LOCKED' &&
              backendMessage.trim().isNotEmpty)
          ? backendMessage
          : "Tài khoản của bạn đã bị khóa. Vui lòng liên hệ quản trị viên.";

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.isRegistered<AuthController>()) {
          Get.find<AuthController>()
              .showAccountLockedDialog(message: displayMessage);
        }
      });
    }
  }
}
