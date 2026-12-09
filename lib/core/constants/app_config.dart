import 'package:ezbiz/core/services/app_http_client.dart';

class AppConfig {
  static const String baseUrl =
      "https://exemplary-unexaggerating-arron.ngrok-free.dev";

  static const Map<String, String> headers = {
    "Content-Type": "application/json",
    // "ngrok-skip-browser-warning": "true",
    'Accept': 'application/json',
  };

  static const String googleServerClientId =
      '407594637726-lg9s4064lus7376tn3kh5kalnj70ju3s.apps.googleusercontent.com';

  static const String defaultProductImage = 'lib/assets/images/no-img.png';

  // Client HTTP trung tâm tự động chặn tài khoản bị khóa
  static final AppHttpClient client = AppHttpClient();
}
