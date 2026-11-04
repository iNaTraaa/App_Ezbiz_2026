import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ezbiz/core/constants/app_config.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:ezbiz/modules/tax_ai/services/chat_AI_service.dart';

// Các trạng thái của chat
enum ChatState { idle, thinking, streaming, completed, error }

class ChatAiPage extends StatefulWidget {
  const ChatAiPage({super.key});
  @override
  State<ChatAiPage> createState() => _ChatAiPageState();
}

class _ChatAiPageState extends State<ChatAiPage> with TickerProviderStateMixin {
  // Controller nhập liệu chat
  final TextEditingController _controller = TextEditingController();
  // Controller cuộn danh sách tin nhắn
  final ScrollController _scrollController = ScrollController();
  // Focus cho input chat
  final FocusNode _focusNode = FocusNode();

  // Animation cho overlay lịch sử chat
  late AnimationController _historyAnimController;
  late Animation<Offset> _historySlideAnimation;
  late Animation<double> _historyFadeAnimation;

  // Trạng thái chat hiện tại
  ChatState _currentState = ChatState.idle;
  // Danh sách tin nhắn
  final List<Map<String, dynamic>> _messages = [];
  // Tự động cuộn xuống khi có tin nhắn mới
  bool _isAutoScroll = true;
  // Hiện nút nhảy xuống cuối
  bool _showScrollToBottom = false;
  // Hiện overlay lịch sử chat
  bool _showHistory = false;
  // Đang tải dữ liệu
  bool _isLoading = true;

  // Kết nối websocket
  bool _isSocketConnected = false;
  // ID của request hiện tại
  String? _currentRequestId;
  // ID của tin nhắn người dùng vừa gửi (để phục vụ xóa mềm)
  String? _currentUserMessageId;

  // Thông báo lỗi kết nối
  final String _connectionErrorMessage =
      "Xin lỗi, bạn vui lòng kiểm tra lại kết nối internet hoặc thử lại sau ít phút.";

  // Hiệu ứng gõ chữ từng ký tự
  String _aiProfile = "";
  String _aiResponseBuffer = '';
  bool _isApiDone = false;
  Timer? _typewriterTimer;

  // Trạng thái phiên người dùng
  String _userId = '';

  // Websocket gửi/nhận dữ liệu AI
  WebSocketChannel? _channel;
  StreamSubscription? _streamSubscription;
  String get _wsUrl => dotenv.env['WS_URL'] ?? 'ws://10.0.2.2:8686/ws/chat';
  // Lấy URL HTTP API (Fallback về localhost nếu không có env)
  String get _apiUrl => dotenv.env['API_URL'] ?? 'http://10.0.2.2:8686';

  // Danh sách gợi ý trạng thái xử lý
  Timer? _hintTimer;
  int _hintIndex = 0;
  final List<String> _processingHints = [
    "Đang tiếp nhận câu hỏi...",
    "Đang phân tích ngữ cảnh...",
    "Đang tìm kiếm thông tin...",
    "Đang xây dựng câu trả lời...",
    "Đang hoàn tất nội dung..."
  ];

  // Nhận diện giọng nói
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;

  // Quản lý phiên chat và lịch sử
  String _currentSessionId = '';
  List<Map<String, dynamic>> _sessionHistory = [];

  @override
  void initState() {
    super.initState();
    _historyAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _historySlideAnimation = Tween<Offset>(
      begin: const Offset(-1.0, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _historyAnimController,
      curve: Curves.easeOutCubic,
    ));
    _historyFadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _historyAnimController,
      curve: Curves.easeInOut,
    ));
    _initChat(); // Khởi tạo chat
    _scrollController.addListener(_handleScroll); // Theo dõi cuộn
  }

  Future<void> _initChat() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _userId = prefs.getString('user_id') ?? '';

    await _initSpeech();
    await _loadSessionHistory();
    await _loadUserProfile();

    // [LOCAL AI WS] Mở comment nếu muốn kết nối WebSocket AI Local
    // _connectWebSocket();
  }

  // Xử lý kết nối với websocket
  void _connectWebSocket() {
    if (_isSocketConnected && _channel != null) return;

    try {
      final apiKey = dotenv.env['API_KEY'] ?? '';
      _channel = IOWebSocketChannel.connect(
        Uri.parse(_wsUrl),
        headers: {'x-api-key': apiKey},
        // pingInterval: const Duration(seconds: 10),
        connectTimeout: const Duration(seconds: 300),
      );

      _streamSubscription = _channel?.stream.listen(
        (data) {
          if (!_isSocketConnected) {
            setState(() => _isSocketConnected = true);
          }
          _onDataReceived(data);
        },
        onError: (err) {
          debugPrint("WS Error: $err");
          _handleSocketError(err);
        },
        onDone: () {
          debugPrint("WS Done");
          _handleSocketError("Closed");
        },
        cancelOnError: false,
      );

      setState(() => _isSocketConnected = true);
    } catch (e) {
      _handleSocketError(e);
    }
  }

  void _handleSocketError(dynamic err) {
    if (!mounted) return;
    setState(() {
      _isSocketConnected = false;
      // Nếu đang chờ trả lời mà mất mạng -> Báo lỗi
      if (_currentState == ChatState.thinking ||
          _currentState == ChatState.streaming) {
        _handleConnectionFailureInChat();
      }
    });

    _reconnectWebSocket();
  }

  void _reconnectWebSocket() {
    // Đóng kết nối cũ nếu còn
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) _connectWebSocket();
    });
  }

  // Xử lý tin nhắn
  void _sendMessage() async {
    if (_controller.text.trim().isEmpty) return;
    if (_currentState == ChatState.thinking ||
        _currentState == ChatState.streaming) return;

    // Nếu đang lắng nghe thì dừng lại trước khi gửi
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
    }

    final query = _controller.text.trim();
    _controller.clear();
    _focusNode.unfocus();

    // Tạo Request ID mới cho phiên hỏi
    final newRequestId = DateTime.now().millisecondsSinceEpoch.toString();
    setState(() {
      _currentRequestId = newRequestId; // Gán ID mới
      _messages.add({
        'text': query,
        'isUser': true,
        'time': DateTime.now().toIso8601String()
      });
      _isAutoScroll = true;
    });
    _scrollToBottom();

    // Lưu tin nhắn và giữ lại ID để nếu hủy thì update ẩn đi
    _currentUserMessageId = await _saveMessage(query, true);

    await _loadUserProfile();

    /* =========================================================================
     * [LOCAL AI WS] Đoạn code bắt tín hiệu qua WebSocket / API Local
     * Mở comment đoạn này nếu muốn chuyển lại dùng AI Local:
     *
    if (!_isSocketConnected || _channel == null) {
      _handleConnectionFailureInChat();
      return;
    }

    _setChatState(ChatState.thinking);

    try {
      final historyList = _getRecentHistory();

      debugPrint('ai_profile: $_aiProfile');
      final payload = {
        'request_id': newRequestId, // Gửi ID lên server
        'user_id': _getUserId(),
        'query': query,
        'history': historyList,
        'ai_profile': _aiProfile,
      };

      final jsonPayload = json.encode(payload);
      const JsonEncoder encoder = JsonEncoder.withIndent('  ');
      final String prettyPrint = encoder.convert(payload);
      debugPrint("Debug dữ liệu gửi đi");
      debugPrint(prettyPrint);
      _channel?.sink.add(jsonPayload);
    } catch (e) {
      debugPrint("Send Exception: $e");
      _handleConnectionFailureInChat();
    }
     * ========================================================================= */

    // [GEMINI API] Sử dụng ChatAIService với GEMINI_KEY từ .env
    _setChatState(ChatState.thinking);

    try {
      // 1. Chuyển đổi lịch sử chat phù hợp định dạng role 'user' / 'assistant'
      final rawHistory = _getRecentHistory();
      final List<Map<String, String>> chatMessages = [];
      for (final item in rawHistory) {
        final role = (item['role']?.toString().toLowerCase() == 'ai')
            ? 'assistant'
            : 'user';
        final content = item['content']?.toString() ?? '';
        if (content.isNotEmpty) {
          chatMessages.add({
            'role': role,
            'content': content,
          });
        }
      }

      // Thêm câu hỏi hiện tại của người dùng
      chatMessages.add({
        'role': 'user',
        'content': query,
      });

      // 2. Xây dựng System Prompt với vai trò chuyên gia thuế HKD & thông tin hồ sơ
      String systemPrompt =
          "Bạn là trợ lý AI thông minh chuyên về thuế, hóa đơn, kế toán và quy định pháp lý cho Hộ kinh doanh cá thể tại Việt Nam (EzBiz Tax AI).\n"
          "Nhiệm vụ của bạn: giải đáp thắc mắc, hướng dẫn kê khai nộp thuế, phân loại thuế suất doanh thu, chi phí, hóa đơn điện tử chính xác theo quy định pháp luật Việt Nam hiện hành.\n"
          "Phong cách trả lời: chuyên nghiệp, tận tâm, ngắn gọn, dễ hiểu, định dạng Markdown rõ ràng.";

      if (_aiProfile.trim().isNotEmpty) {
        systemPrompt += "\n\nThông tin hồ sơ hộ kinh doanh hiện tại:\n$_aiProfile";
      }

      // 3. Gửi request tới ChatAIService
      final responseText = await ChatAIService.sendMessage(
        messages: chatMessages,
        systemPrompt: systemPrompt,
      );

      // Nếu yêu cầu đã bị hủy trong quá trình chờ phản hồi
      if (_currentRequestId != newRequestId) return;

      if (responseText == null || responseText.trim().isEmpty) {
        _handleConnectionFailureInChat();
        return;
      }

      // 4. Bắt đầu hiển thị câu trả lời dạng hiệu ứng gõ chữ (typewriter)
      _setChatState(ChatState.streaming);
      _addEmptyAiMessage();
      _aiResponseBuffer = _cleanText(responseText);
      _isApiDone = true;
      _startTypewriter();
    } catch (e) {
      debugPrint("ChatAIService error: $e");
      if (_currentRequestId == newRequestId) {
        _handleConnectionFailureInChat();
      }
    }
  }

  // Hủy tin nhắn
  void _cancelRequest() {
    // Nếu đang rảnh
    if (_currentState == ChatState.idle) return;

    // Lưu lại các giá trị cần thiết để xử lý ngầm
    final userId = _getUserId();
    final messageIdToHide = _currentUserMessageId;

    // Cập nhật giao diện input cho người dùng nhập tin nhắn mới
    setState(() {
      // Đưa về idle để mở khóa ô nhập liệu ngay
      _currentState = ChatState.idle;

      // Ngắt liên kết với request cũ
      _currentRequestId = null;
      _currentUserMessageId = null;

      // Dừng các hiệu ứng
      _hintTimer?.cancel();
      _typewriterTimer?.cancel();

      // Xử lý dọn dẹp tin nhắn trên màn hình ngay lập tức
      // if (_messages.isNotEmpty) {
      //   // Nếu tin cuối là AI đang trả lời dở -> Xóa
      //   if (_messages.last['isUser'] == false) {
      //     _messages.removeLast();
      //   }
      //   // Nếu tin kế cuối là User (câu hỏi vừa hỏi) -> Xóa luôn (để người dùng đỡ rối)
      //   if (_messages.isNotEmpty && _messages.last['isUser'] == true) {
      //     _messages.removeLast();
      //   }
      // }

      // Thêm thông báo nhỏ là đã hủy
      _messages.add({
        'text': "Đã dừng câu trả lời.",
        'isUser': false,
        'time': DateTime.now().toIso8601String(),
        'status': 'done',
        'intent': 'ERROR_NOTIFY'
      });

      _isAutoScroll = true;
    });

    _scrollToBottom();

    //  Gọi API ở background
    _handleBackgroundCancellation(userId, messageIdToHide);
  }

  // Hàm phụ trợ xử lý ngầm để code gọn hơn
  Future<void> _handleBackgroundCancellation(
      String userId, String? msgId) async {
    try {
      /* =======================================================================
       * [LOCAL AI] Gọi API Stop ngầm tới server AI Local
       *
      final uri = Uri.parse('$_apiUrl/chat/stop');

      http
          .post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'user_id': userId}),
      )
          .then((response) {
        debugPrint("Đã gửi tới api stop: $userId");
      }).catchError((err) {
        debugPrint("Lỗi gọi API Stop ngầm: $err");
      });
       * ======================================================================= */

      // b. Cập nhật ẩn tin nhắn (Soft Delete)
      if (msgId != null) {
        final headers = await _getHeaders();
        await http.put(
          Uri.parse(
              "${AppConfig.baseUrl}/api/chat/sessions/$_currentSessionId/messages/$msgId/hide"),
          headers: headers,
        );
      }

      /* =======================================================================
       * [LOCAL AI WS] Reset socket local
       *
      _reconnectWebSocket();
       * ======================================================================= */
    } catch (e) {
      debugPrint("Lỗi xử lý hủy ngầm: $e");
    }
  }

  void _handleConnectionFailureInChat() {
    if (!mounted) return;

    setState(() {
      _messages.add({
        'text': _connectionErrorMessage,
        'isUser': false,
        'time': DateTime.now().toIso8601String(),
        'status': 'done',
        'intent': 'ERROR_NOTIFY'
      });
      _currentState = ChatState.idle;
      _hintTimer?.cancel();
      _currentRequestId = null; // Reset ID khi lỗi
    });

    // _saveMessage(_connectionErrorMessage, false);
    _scrollToBottom();

    // [LOCAL AI WS] Uncomment nếu dùng lại WebSocket local
    // if (!_isSocketConnected) _reconnectWebSocket();
  }

  // Nhận data và kiểm tra id
  void _onDataReceived(dynamic data) async {
    // Kiểm tra ID: Nếu ID hiện tại là null (đã hủy) thì bỏ qua
    if (_currentRequestId == null) {
      return;
    }

    String rawString = data.toString();

    if (_currentState == ChatState.thinking ||
        _currentState == ChatState.idle) {
      _setChatState(ChatState.streaming);
      _addEmptyAiMessage();
      _startTypewriter();
    }

    try {
      final decoded = json.decode(rawString);
      if (decoded['response'] != null) {
        String rawChunk = decoded['response'].toString();
        _aiResponseBuffer += _cleanText(rawChunk);
      }
      if (decoded['status'] == 'done') {
        if (mounted && _messages.isNotEmpty && !_messages.last['isUser']) {
          _messages.last['intent'] = decoded['intent'];
        }
        _isApiDone = true;
      }
    } catch (e) {
      _aiResponseBuffer += _cleanText(rawString);
    }
  }

  // Các hàm UI
  // Bắt đầu tính thời gian processing hint
  void _startHintTimer() {
    _hintIndex = 0;
    _hintTimer?.cancel();
    _hintTimer = Timer.periodic(const Duration(seconds: 13), (timer) {
      if (_hintIndex < _processingHints.length - 2) {
        setState(() => _hintIndex++);
      }
    });
  }

  // Hiệu ứng khi render kết quả
  void _startTypewriter() {
    _typewriterTimer?.cancel();
    _typewriterTimer =
        Timer.periodic(const Duration(milliseconds: 70), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_currentRequestId == null) {
        timer.cancel();
        return;
      }

      if (_messages.isEmpty || _messages.last['isUser']) return;

      String displayedText = _messages.last['text'];
      int bufferLength = _aiResponseBuffer.length;

      if (displayedText.length < bufferLength) {
        setState(() {
          int diff = bufferLength - displayedText.length;
          int step = (diff > 50)
              ? 5
              : (diff > 20)
                  ? 2
                  : 1;
          int nextLength = displayedText.length + step;
          if (nextLength > bufferLength) nextLength = bufferLength;
          _messages.last['text'] = _aiResponseBuffer.substring(0, nextLength);
        });
        if (_isAutoScroll) _scrollToBottom();
      } else if (_isApiDone) {
        timer.cancel();
        _fastForwardHintsAndFinish();
      }
    });
  }

  // Hàm load profile khi gửi tin nhắn
  Future<void> _loadUserProfile() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/ai-profile"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data.containsKey('ai_profile')) {
          final rawProfile = data['ai_profile'];
          setState(() {
            if (rawProfile is Map) {
              _aiProfile = json.encode(rawProfile);
            } else {
              _aiProfile = rawProfile.toString();
            }
          });
        }
      }
    } catch (e) {
      debugPrint("Lỗi load user profile: $e");
    }
  }

  Future<void> _fastForwardHintsAndFinish() async {
    _hintTimer?.cancel();
    // Nếu đã hủy thì không làm gì cả
    if (_currentRequestId == null) return;

    int targetIndex = _processingHints.length - 1;

    while (_hintIndex < targetIndex) {
      if (!mounted || _currentRequestId == null) return;
      await Future.delayed(const Duration(milliseconds: 100));
      setState(() => _hintIndex++);
    }

    if (mounted && _currentRequestId != null) {
      await Future.delayed(const Duration(milliseconds: 500));
      _finalizeAiResponse();
    }
  }

  void _setChatState(ChatState newState) {
    if (!mounted) return;
    setState(() => _currentState = newState);
    if (newState == ChatState.thinking) {
      _startHintTimer();
    } else {
      _hintTimer?.cancel();
    }
  }

  void _addEmptyAiMessage() {
    _aiResponseBuffer = '';
    _isApiDone = false;
    setState(() {
      _messages.add({
        'text': '',
        'isUser': false,
        'time': DateTime.now().toIso8601String(),
        'status': 'streaming',
        'intent': null,
      });
    });
  }

  void _finalizeAiResponse() {
    // Check lần cuối
    if (_currentRequestId == null) return;

    setState(() {
      if (_messages.isNotEmpty && !_messages.last['isUser']) {
        _messages.last['status'] = 'done';
        _messages.last['text'] = _aiResponseBuffer;
      }
    });

    _setChatState(ChatState.completed);
    _typewriterTimer?.cancel();
    _saveMessage(_messages.last['text'], false);

    // Reset ID về null sau khi hoàn thành
    _currentRequestId = null;

    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) _setChatState(ChatState.idle);
    });
  }

  // Hàm xử lý cuộn tin nhắn
  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    final isAtBottom = maxScroll - currentScroll <= 150;

    if (isAtBottom) {
      if (!_isAutoScroll) setState(() => _isAutoScroll = true);
      if (_showScrollToBottom) setState(() => _showScrollToBottom = false);
    } else {
      if (_isAutoScroll) setState(() => _isAutoScroll = false);
      if (!_showScrollToBottom) setState(() => _showScrollToBottom = true);
    }
  }

  // Hàm cuộn xuống dưới cùng
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && _isAutoScroll) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _getUserId() => _userId;

  Future<Map<String, String>> _getHeaders() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? jwtToken = prefs.getString('user_token');
    return {
      ...AppConfig.headers,
      if (jwtToken != null && jwtToken.isNotEmpty)
        "Authorization": "Bearer $jwtToken"
    };
  }

  // Hàm load lịch sử đoạn chat
  Future<void> _loadSessionHistory() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/api/chat/sessions"),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        setState(() {
          _sessionHistory = list
              .map((item) => {
                    'id': item['id'],
                    'title': item['title'] ?? 'Cuộc trò chuyện mới',
                    'updatedAt': item['updatedAt'],
                  })
              .toList();
          _isLoading = false;
        });
      }

      if (_sessionHistory.isNotEmpty) {
        // Kiểm tra xem session đang chọn có còn tồn tại trong list mới tải về không
        bool currentExists =
            _sessionHistory.any((s) => s['id'] == _currentSessionId);

        // Nếu session hiện tại không còn hoặc chưa có ID nào được chọn
        if (!currentExists || _currentSessionId.isEmpty) {
          // Chuyển sang session đầu tiên trong danh sách
          setState(() {
            _currentSessionId = _sessionHistory.first['id'];
          });
          await _loadMessages();
        }
      } else {
        // Nếu danh sách rỗng sau khi load, tạo mới 1 cái tại đây
        await _createNewSession();
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // Hàm load tin nhắn
  Future<void> _loadMessages() async {
    // Reset bộ đệm hiển thị AI để tránh hiển thị rác từ session cũ
    _aiResponseBuffer = '';
    _isApiDone = true;

    // Xóa trên UI
    setState(() {
      _messages.clear();
      _isLoading = true;
    });

    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse(
            "${AppConfig.baseUrl}/api/chat/sessions/$_currentSessionId/messages"),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        if (!mounted) return;

        setState(() {
          _messages.clear();
          final loadedMessages = list.map((item) => {
                'text': item['text'],
                'isUser': item['isUser'],
                'time': item['timestamp'],
                'status': 'done',
                'intent': item['intent']
              });

          _messages.addAll(
              loadedMessages.where((msg) => msg['intent'] != 'ERROR_NOTIFY'));

          _showScrollToBottom = false;
          _isAutoScroll = true;
          _isLoading = false; // Tắt loading
        });
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint("Lỗi tải tin nhắn: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Hàm lưu tin nhắn lên backend
  Future<String?> _saveMessage(String text, bool isUser) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse(
            "${AppConfig.baseUrl}/api/chat/sessions/$_currentSessionId/messages"),
        headers: headers,
        body: jsonEncode({
          'text': text,
          'isUser': isUser,
          'isHidden': 0,
          'intent':
              !isUser && _messages.isNotEmpty ? _messages.last['intent'] : null
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // Đổi tên tiêu đề session tự động dựa trên tin nhắn đầu tiên
        if (isUser) {
          int index =
              _sessionHistory.indexWhere((s) => s['id'] == _currentSessionId);
          if (index != -1) {
            if (_sessionHistory[index]['title'] == 'Cuộc trò chuyện mới') {
              String newTitle =
                  text.length > 30 ? "${text.substring(0, 30)}..." : text;

              await http.put(
                Uri.parse(
                    "${AppConfig.baseUrl}/api/chat/sessions/$_currentSessionId?title=${Uri.encodeComponent(newTitle)}"),
                headers: headers,
              );

              setState(() {
                _sessionHistory[index]['title'] = newTitle;
              });
            }
          }
        }

        return data['message_id'] as String?;
      }
    } catch (e) {
      debugPrint("Lỗi lưu tin nhắn: $e");
    }
    return null;
  }

  // Hàm tạo session mới
  Future<void> _createNewSession() async {
    // Nếu đang chat dở ở session cũ thì hủy trước
    if (_currentState == ChatState.thinking ||
        _currentState == ChatState.streaming) {
      _cancelRequest();
    }

    // Kiểm tra xem session hiện tại có tin nhắn không (tránh tạo rác)
    if (_currentSessionId.isNotEmpty && _messages.isEmpty) {
      _closeHistory();
      return;
    }

    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse("${AppConfig.baseUrl}/api/chat/sessions"),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _typewriterTimer?.cancel();
        _hintTimer?.cancel();
        _aiResponseBuffer = '';
        _currentUserMessageId = null;

        setState(() {
          _currentSessionId = data['id'];
          _messages.clear();
          _showScrollToBottom = false;
          _currentState = ChatState.idle;

          _sessionHistory.insert(0, {
            'id': data['id'],
            'title': data['title'],
            'updatedAt': data['updatedAt'],
          });

          if (_sessionHistory.length > 6) {
            _sessionHistory.removeLast();
          }
        });
      }
    } catch (e) {
      debugPrint("Lỗi tạo session mới: $e");
    }

    _closeHistory();
  }

  // Xóa mềm session
  Future<void> _softDeleteSession(String sessionId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse("${AppConfig.baseUrl}/api/chat/sessions/$sessionId"),
        headers: headers,
      );

      if (response.statusCode == 200) {
        setState(() {
          _sessionHistory.removeWhere((item) => item['id'] == sessionId);
        });
        await _loadSessionHistory();
      }
    } catch (e) {
      debugPrint("Lỗi xóa session: $e");
    }
  }

  // Hàm lấy lấy lịch sử (5 cặp rag)
  List<Map<String, String>> _getRecentHistory() {
    // List tạm chứa kqua từ gần nhất - xa
    List<Map<String, String>> tempHistory = [];

    // Set kiểm tra trùng lặp nội dung
    Set<String> seenSignatures = {};

    int index = _messages.length - 1;
    bool foundAnchor = false; // Tìm cặp done gần nhất
    int ragCount = 0; // Đếm số lượng cặp RAG đã lấy

    // Hàm check trùng
    String createSignature(String u, String a) => "${u.trim()}|${a.trim()}";

    // Duyệt ngược từ tin nhắn mới nhất về cũ nhất
    while (index > 0) {
      final aiMsg = _messages[index];

      // Chỉ xét nếu đây là tin nhắn của AI
      if (aiMsg['isUser'] == false) {
        // Kiểm tra tin nhắn liền trước có phải của User không (để thành 1 cặp)
        final userMsg = _messages[index - 1];

        if (userMsg['isUser'] == true) {
          final String aiText = aiMsg['text']?.toString() ?? "";
          final String userText = userMsg['text']?.toString() ?? "";
          final String status = aiMsg['status']?.toString() ?? "";
          final String intent =
              aiMsg['intent']?.toString() ?? ""; // Intent từ server trả về

          // Bỏ qua các tin nhắn lỗi hệ thống
          if (intent == 'ERROR_NOTIFY') {
            index--;
            continue;
          }

          bool shouldAdd = false;

          // Lấy cặp done gần nhất
          if (!foundAnchor) {
            if (status == 'done') {
              shouldAdd = true;
              foundAnchor = true; // Đánh dấu đã tìm thấy
            }
          }
          // Lấy 5 cặp rag + done tiếp theo
          else if (ragCount < 5) {
            if (status == 'done' && intent == 'RAG_REQUIRED') {
              shouldAdd = true;
              ragCount++;
            }
          }

          // Thêm các cặp vào danh sách trùng
          if (shouldAdd) {
            String signature = createSignature(userText, aiText);

            // Nếu chưa tồn tại trong set thì mới thêm
            if (!seenSignatures.contains(signature)) {
              seenSignatures.add(signature);

              // Thêm vào list tạm
              tempHistory.add({"role": "AI", "content": aiText});
              tempHistory.add({"role": "User", "content": userText});

              // Bỏ qua tin nhắn User ghép cặp
              index -= 2;
              continue;
            } else {
              // Nếu trùng thì hoàn trả lại số lượng ragCount
              if (foundAnchor && ragCount > 0 && intent == 'RAG_REQUIRED') {
                ragCount--;
              }
            }
          }
        }
      }

      // Lùi index để tiếp tục duyệt
      index--;
    }

    // Đảo ngược từ cũ thành mới
    return tempHistory.reversed.toList();
  }

  // Mở overlay lịch sử chat với hiệu ứng
  void _openHistory() {
    setState(() {
      _showHistory = true;
    });
    _historyAnimController.forward();
  }

  // Đóng overlay lịch sử chat với hiệu ứng
  void _closeHistory() {
    _historyAnimController.reverse().then((_) {
      if (mounted) {
        setState(() {
          _showHistory = false;
        });
      }
    });
  }

  Widget _buildHeaderButton({
    required IconData icon,
    required VoidCallback onTap,
    required bool isPrimary,
    String? tooltip,
  }) {
    const primaryColor = Colors.blueAccent;
    final borderRadius = BorderRadius.circular(12);
    return Tooltip(
      message: tooltip ?? "",
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isPrimary ? primaryColor : primaryColor.withOpacity(0.08),
          borderRadius: borderRadius,
          border: isPrimary
              ? null
              : Border.all(color: primaryColor.withOpacity(0.2)),
          boxShadow: isPrimary
              ? [
                  BoxShadow(
                    color: primaryColor.withOpacity(0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  )
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: isPrimary ? Colors.white : primaryColor,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Giao diện
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Column(
            children: [
              // Header
              Container(
                color: Colors.white,
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildHeaderButton(
                          icon: Icons.history_rounded,
                          onTap: _openHistory,
                          isPrimary: false,
                          tooltip: "Lịch sử cuộc trò chuyện",
                        ),
                        _buildHeaderButton(
                          icon: Icons.add_rounded,
                          onTap: _createNewSession,
                          isPrimary: true,
                          tooltip: "Bắt đầu cuộc trò chuyện mới",
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 0),
                  child: _buildMessageList(),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                child: _buildStatusIndicator(),
              ),
              _buildInputArea(),
            ],
          ),
          if (_showHistory) _buildHistoryOverlay(),
          if (_showScrollToBottom) _buildJumpToBottomButton(),
        ],
      ),
    );
  }

  String _cleanText(String input) {
    return input
        .replaceAll(r'\text', '') // Bỏ text
        .replaceAll(r'{}', '') // Loại bỏ ,{}
        .replaceAll(r'\times', 'x'); // Chuyển \times thành x
  }

  // Listview chat
  Widget _buildMessageList() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_messages.isEmpty) return _buildEmptyState();

    // Nếu status indicator hiện, thêm padding phía dưới để không bị che
    final double statusHeight =
        (_currentState == ChatState.thinking) ? 46.0 : 30.0;
    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.only(
          top: 0, left: 16, right: 16, bottom: 16 + statusHeight),
      itemCount: _messages.length,
      itemBuilder: (context, index) => _buildMessageBubble(_messages[index]),
    );
  }

  // Xây dựng giao diện tin nhắn
  Widget _buildMessageBubble(Map<String, dynamic> msg) {
    final bool isUser = msg['isUser'];
    final bool isError = msg['intent'] == 'ERROR_NOTIFY';
    String displayText = msg['text'];

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser)
            CircleAvatar(
              radius: 14,
              backgroundColor: const Color.fromARGB(255, 255, 255, 255),
              child: ClipOval(
                child: Image.asset(
                  'lib/assets/images/logo_eb.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                      Icons.auto_awesome,
                      color: Colors.blueAccent,
                      size: 14),
                ),
              ),
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser
                    ? Colors.blueAccent
                    : (isError ? Colors.red.shade50 : const Color(0xFFF1F3F4)),
                borderRadius: BorderRadius.circular(16),
                border: isError ? Border.all(color: Colors.red.shade200) : null,
              ),
              child: isUser
                  ? Text(msg['text'],
                      style: const TextStyle(color: Colors.white, fontSize: 15))
                  : MarkdownBody(
                      data: displayText,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet(
                        p: TextStyle(
                            color:
                                isError ? Colors.red.shade800 : Colors.black87,
                            fontSize: 15,
                            height: 1.5),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // Giao diện processing hint
  Widget _buildStatusIndicator() {
    if (_currentState != ChatState.thinking) return const SizedBox(height: 0);
    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        color: Colors.transparent,
        child: Row(
          children: [
            const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Text(_processingHints[_hintIndex],
                style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }

  // Giao diện input
  Widget _buildInputArea() {
    // Trạng thái đang xử lý (Thinking hoặc Streaming)
    final bool isProcessing = _currentState == ChatState.thinking ||
        _currentState == ChatState.streaming;

    return Container(
      padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).padding.bottom + 45),
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 255, 255, 255),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -2))
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F3F4),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      maxLines: 5,
                      minLines: 1,
                      // Chỉ cho nhập liệu khi không xử lý
                      enabled: !isProcessing,
                      decoration: const InputDecoration(
                          hintText: "Nhập tin nhắn...",
                          border: InputBorder.none),
                    ),
                  ),
                  // Icon mic
                  IconButton(
                    icon: Icon(
                      Icons.mic_none,
                      color: _isListening
                          ? Colors.blueAccent
                          : Colors.grey.shade600,
                    ),
                    // Đổi màu mic khi đang lắng nghe
                    onPressed: isProcessing ? null : _toggleListening,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Thay đổi button dựa vào trạng thái xử lý
          GestureDetector(
            // Dùng hàm ẩn danh để xử lý type mismatch void/Future
            onTap: () {
              if (isProcessing) {
                _cancelRequest();
              } else {
                _sendMessage();
              }
            },
            child: CircleAvatar(
              radius: 22,
              // Đổi màu: Đỏ nếu Hủy, Xanh nếu Gửi
              backgroundColor:
                  isProcessing ? Colors.red.shade400 : Colors.blueAccent,
              child: isProcessing
                  // Icon Hủy hoặc Dừng
                  ? const Icon(Icons.stop_rounded,
                      color: Colors.white, size: 24)
                  : const Icon(Icons.send, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  // Buttom scroll
  Widget _buildJumpToBottomButton() {
    return Positioned(
      bottom: MediaQuery.of(context).padding.bottom + 110,
      right: 16,
      child: FloatingActionButton.small(
        elevation: 2,
        backgroundColor: Colors.white,
        onPressed: () {
          setState(() => _isAutoScroll = true);
          _scrollToBottom();
        },
        child: const Icon(Icons.keyboard_arrow_down, color: Colors.blueAccent),
      ),
    );
  }

  // Giao diện lúc chưa có đoạn chat
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            'lib/assets/images/logo_eb.png',
            width: 95,
            height: 95,
            fit: BoxFit.contain, // Giữ tỉ lệ ảnh không bị méo
          ),
          const SizedBox(height: 5),
          const Text(
            "Bắt đầu cuộc trò chuyện mới về thuế",
            style: TextStyle(
                color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // Hàm định dạng ngày giờ cho danh sách lịch sử
  String _formatSessionDate(dynamic updatedAt) {
    if (updatedAt == null) return '';
    try {
      DateTime date;
      if (updatedAt is String) {
        date = DateTime.parse(updatedAt).toLocal();
      } else if (updatedAt is DateTime) {
        date = updatedAt;
      } else {
        date = DateTime.parse(updatedAt.toString()).toLocal();
      }
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0 && now.day == date.day) {
        return "Hôm nay, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
      } else if (difference.inDays == 1 ||
          (difference.inDays == 0 && now.day != date.day)) {
        return "Hôm qua, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
      } else if (difference.inDays < 7) {
        String weekdayStr = "";
        switch (date.weekday) {
          case DateTime.monday:
            weekdayStr = "Thứ 2";
            break;
          case DateTime.tuesday:
            weekdayStr = "Thứ 3";
            break;
          case DateTime.wednesday:
            weekdayStr = "Thứ 4";
            break;
          case DateTime.thursday:
            weekdayStr = "Thứ 5";
            break;
          case DateTime.friday:
            weekdayStr = "Thứ 6";
            break;
          case DateTime.saturday:
            weekdayStr = "Thứ 7";
            break;
          case DateTime.sunday:
            weekdayStr = "Chủ nhật";
            break;
        }
        return "$weekdayStr, lúc ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
      }
      return "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
    } catch (e) {
      return '';
    }
  }

  // Giao diện lịch sử đoạn chat
  Widget _buildHistoryOverlay() {
    return GestureDetector(
      onTap: _closeHistory,
      child: FadeTransition(
        opacity: _historyFadeAnimation,
        child: Container(
          color: Colors.black.withOpacity(0.4),
          child: Row(
            children: [
              SlideTransition(
                position: _historySlideAnimation,
                child: GestureDetector(
                  onTap:
                      () {}, // Ngăn chặn sự kiện tap lan truyền vào trong menu sidebar
                  child: Container(
                    width: MediaQuery.of(context).size.width * 0.8,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        topRight: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 15,
                          offset: Offset(4, 0),
                        )
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header của Sidebar
                        Container(
                          height: 56,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border(
                              bottom: BorderSide(
                                color: Colors.black.withOpacity(0.06),
                                width: 1,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.history_rounded,
                                color: Colors.black87,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  "Lịch sử trò chuyện",
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _closeHistory,
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 20,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: _sessionHistory.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.history_toggle_off_rounded,
                                        size: 40,
                                        color: Colors.grey.shade400,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        "Không có lịch sử",
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        "Các cuộc trò chuyện sẽ hiện ở đây",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade500,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.builder(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  itemCount: _sessionHistory.length,
                                  itemBuilder: (context, index) {
                                    final s = _sessionHistory[index];
                                    final isSelected =
                                        _currentSessionId == s['id'];

                                    return Dismissible(
                                      key: Key(s['id']),
                                      direction: DismissDirection.endToStart,
                                      background: Container(
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade50,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        padding:
                                            const EdgeInsets.only(right: 16),
                                        alignment: Alignment.centerRight,
                                        child: Icon(
                                          Icons.delete_outline_rounded,
                                          color: Colors.red.shade600,
                                          size: 20,
                                        ),
                                      ),
                                      onDismissed: (direction) {
                                        _softDeleteSession(s['id']);
                                      },
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? Colors.blueAccent
                                                  .withOpacity(0.08)
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: ListTile(
                                          dense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 12, vertical: 2),
                                          leading: Icon(
                                            isSelected
                                                ? Icons.chat_bubble_rounded
                                                : Icons
                                                    .chat_bubble_outline_rounded,
                                            size: 18,
                                            color: isSelected
                                                ? Colors.blueAccent
                                                : Colors.black54,
                                          ),
                                          title: Text(
                                            s['title'],
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: isSelected
                                                    ? FontWeight.w600
                                                    : FontWeight.normal,
                                                color: isSelected
                                                    ? Colors.blueAccent
                                                    : Colors.black87),
                                          ),
                                          subtitle: s['updatedAt'] != null
                                              ? Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: 2),
                                                  child: Text(
                                                    _formatSessionDate(
                                                        s['updatedAt']),
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: isSelected
                                                          ? Colors.blueAccent
                                                              .withOpacity(0.7)
                                                          : Colors
                                                              .grey.shade500,
                                                    ),
                                                  ),
                                                )
                                              : null,
                                          onTap: () async {
                                            // Dọn dẹp session cũ
                                            // Nếu đang chat dở mà chuyển session thì hủy luôn
                                            if (_currentState ==
                                                    ChatState.thinking ||
                                                _currentState ==
                                                    ChatState.streaming) {
                                              _cancelRequest();
                                              // Chờ cho state kịp cập nhật
                                              await Future.delayed(
                                                  const Duration(
                                                      milliseconds: 50));
                                            }

                                            // Stop các timer chạy ngầm
                                            _typewriterTimer?.cancel();
                                            _hintTimer?.cancel();
                                            _aiResponseBuffer = '';
                                            _currentUserMessageId = null;

                                            // Chuyển sang session mới
                                            setState(() {
                                              _currentSessionId = s['id'];
                                              _showScrollToBottom = false;
                                              _isAutoScroll = true;
                                              _currentState = ChatState.idle;

                                              // Xóa ngay tin nhắn trên UI để không bị hiển thị nhầm
                                              _messages.clear();
                                            });

                                            _closeHistory();

                                            // Tải tin nhắn mới
                                            await _loadMessages();
                                          },
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  // Speech to text
  Future<void> _initSpeech() async => await _speech.initialize();
  Future<void> _toggleListening() async {
    if (!_isListening) {
      // Khởi tạo nhận diện tiếng Việt
      bool available = await _speech.initialize();
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          localeId: 'vi_VN', // Nhận diện tiếng Việt
          onResult: (val) {
            // Chỉ cập nhật input nếu vẫn đang lắng nghe
            if (_isListening) {
              setState(() => _controller.text = val.recognizedWords);
            }
          },
        );
      }
    } else {
      await _speech.stop();
      setState(() => _isListening = false);
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _typewriterTimer?.cancel();
    _streamSubscription?.cancel();
    _channel?.sink.close();
    _scrollController.dispose();
    _controller.dispose();
    _focusNode.dispose();
    _historyAnimController.dispose();
    super.dispose();
  }
}
