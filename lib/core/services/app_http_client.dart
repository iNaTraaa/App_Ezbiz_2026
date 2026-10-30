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
    String? detail;
    if (decoded is Map) {
      detail = (decoded['detail'] ?? decoded['message'] ?? decoded['error'])
          ?.toString();
    } else if (decoded is String) {
      detail = decoded;
    }

    final detailLower = detail?.toLowerCase() ?? '';
    final isLocked = statusCode == 403 &&
        (detail == 'ACCOUNT_LOCKED');

    if (isLocked) {
      final String message = (detail != null &&
              detail != 'ACCOUNT_LOCKED' &&
              detail.trim().isNotEmpty)
          ? detail
          : "Tài khoản của bạn đã bị khóa";

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.isRegistered<AuthController>()) {
          Get.find<AuthController>().showAccountLockedDialog(message: message);
        }
      });
    }
  }
}

