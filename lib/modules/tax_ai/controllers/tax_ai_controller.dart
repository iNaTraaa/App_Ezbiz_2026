import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:ezbiz/modules/tax_ai/models/chat_state.dart';
import 'package:ezbiz/modules/tax_ai/services/chat_AI_service.dart';
import 'package:ezbiz/modules/tax_ai/services/chat_session_service.dart';

class TaxAiController extends ChangeNotifier {
  // Controllers
  final TextEditingController textController = TextEditingController();
  final ScrollController scrollController = ScrollController();
  final FocusNode focusNode = FocusNode();

  // State
  ChatState _currentState = ChatState.idle;
  ChatState get currentState => _currentState;

  final List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> get messages => List.unmodifiable(_messages);

  List<Map<String, dynamic>> _sessionHistory = [];
  List<Map<String, dynamic>> get sessionHistory => List.unmodifiable(_sessionHistory);

  String _currentSessionId = '';
  String get currentSessionId => _currentSessionId;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  bool _isAutoScroll = true;
  bool get isAutoScroll => _isAutoScroll;

  bool _showScrollToBottom = false;
  bool get showScrollToBottom => _showScrollToBottom;

  bool _isListening = false;
  bool get isListening => _isListening;

  int _hintIndex = 0;
  int get hintIndex => _hintIndex;

  final List<String> processingHints = [
    "Đang tiếp nhận câu hỏi...",
    "Đang phân tích ngữ cảnh...",
    "Đang tìm kiếm thông tin...",
    "Đang xây dựng câu trả lời...",
    "Đang hoàn tất nội dung..."
  ];

  // Request & animation tracking
  String? _currentRequestId;
  String? _currentUserMessageId;
  String _aiProfile = "";
  String _aiResponseBuffer = '';
  bool _isApiDone = false;
  Timer? _typewriterTimer;
  Timer? _hintTimer;

  // Speech to text
  final stt.SpeechToText _speech = stt.SpeechToText();

  // Thông báo lỗi mặc định
  final String _connectionErrorMessage =
      "Xin lỗi, bạn vui lòng kiểm tra lại kết nối internet hoặc thử lại sau ít phút.";

  TaxAiController() {
    scrollController.addListener(_handleScroll);
  }

  // Khởi tạo controller
  Future<void> init() async {
    if (_sessionHistory.isNotEmpty || _messages.isNotEmpty) return;
    _isLoading = true;
    notifyListeners();

    await _initSpeech();
    await _loadSessionHistory();
    await _loadUserProfile();

    /* =========================================================================
     * [LOCAL AI WS] Mở comment bên dưới nếu muốn kết nối WebSocket AI Local
     * _connectWebSocket();
     * ========================================================================= */
  }

  Future<void> _initSpeech() async {
    try {
      await _speech.initialize();
    } catch (e) {
      debugPrint("[TaxAiController] Lỗi khởi tạo speech-to-text: $e");
    }
  }

  Future<void> toggleListening() async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        _isListening = true;
        notifyListeners();
        _speech.listen(
          localeId: 'vi_VN',
          onResult: (val) {
            if (_isListening) {
              textController.text = val.recognizedWords;
              notifyListeners();
            }
          },
        );
      }
    } else {
      await _speech.stop();
      _isListening = false;
      notifyListeners();
    }
  }

  Future<void> _loadUserProfile() async {
    _aiProfile = await ChatSessionService.loadUserProfile();
  }

  Future<void> _loadSessionHistory() async {
    _sessionHistory = await ChatSessionService.loadSessions();

    if (_sessionHistory.isNotEmpty) {
      bool currentExists =
          _sessionHistory.any((s) => s['id'] == _currentSessionId);
      if (!currentExists || _currentSessionId.isEmpty) {
        _currentSessionId = _sessionHistory.first['id'];
        await _loadMessages();
      } else {
        _isLoading = false;
        notifyListeners();
      }
    } else {
      await createNewSession();
    }
  }

  Future<void> _loadMessages() async {
    _aiResponseBuffer = '';
    _isApiDone = true;
    _messages.clear();
    _isLoading = true;
    notifyListeners();

    final loadedMessages =
        await ChatSessionService.loadMessages(_currentSessionId);
    _messages.clear();
    _messages.addAll(loadedMessages);
    _showScrollToBottom = false;
    _isAutoScroll = true;
    _isLoading = false;
    notifyListeners();
    jumpToBottomInstantly();
  }

  // Gửi tin nhắn
  Future<void> sendMessage() async {
    final query = textController.text.trim();
    if (query.isEmpty) return;
    if (_currentState == ChatState.thinking ||
        _currentState == ChatState.streaming) return;

    if (_isListening) {
      await _speech.stop();
      _isListening = false;
    }

    textController.clear();
    focusNode.unfocus();

    final newRequestId = DateTime.now().millisecondsSinceEpoch.toString();
    _currentRequestId = newRequestId;
    _messages.add({
      'text': query,
      'isUser': true,
      'time': DateTime.now().toIso8601String(),
    });
    _isAutoScroll = true;
    notifyListeners();
    scrollToBottom();

    // Lưu tin nhắn người dùng lên server
    _currentUserMessageId = await ChatSessionService.saveMessage(
      sessionId: _currentSessionId,
      text: query,
      isUser: true,
    );

    // Cập nhật tiêu đề session tự động nếu là tin nhắn đầu tiên
    _checkAndUpdateTitle(query);

    // Load lại hồ sơ mới nhất nếu cần
    await _loadUserProfile();

    /* =========================================================================
     * [LOCAL AI WS] Đoạn code gửi tin nhắn qua WebSocket Local
     * Mở comment đoạn này nếu muốn chuyển lại dùng AI Local:
     *
     * _channel?.sink.add(jsonPayload);
     * ========================================================================= */

    // [GEMINI API] Gọi ChatAIService
    _setChatState(ChatState.thinking);

    try {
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

      chatMessages.add({
        'role': 'user',
        'content': query,
      });

      String systemPrompt = "";
      if (_aiProfile.trim().isNotEmpty) {
        systemPrompt = "Thông tin hồ sơ hộ kinh doanh hiện tại:\n$_aiProfile";
      }

      final responseText = await ChatAIService.sendMessage(
        messages: chatMessages,
        systemPrompt: systemPrompt,
      );

      if (_currentRequestId != newRequestId) return;

      if (responseText == null || responseText.trim().isEmpty) {
        _handleConnectionFailureInChat();
        return;
      }

      _setChatState(ChatState.streaming);
      _addEmptyAiMessage();
      _aiResponseBuffer = responseText
          .replaceAll(r'\text', '')
          .replaceAll(r'{}', '')
          .replaceAll(r'\times', 'x');
      _isApiDone = true;
      _startTypewriter();
    } catch (e) {
      debugPrint("[TaxAiController] Exception during send: $e");
      if (_currentRequestId == newRequestId) {
        _handleConnectionFailureInChat();
      }
    }
  }

  // Hủy tin nhắn đang trả lời
  void cancelRequest() {
    if (_currentState == ChatState.idle) return;

    final msgIdToHide = _currentUserMessageId;
    final sessionId = _currentSessionId;

    _currentState = ChatState.idle;
    _currentRequestId = null;
    _currentUserMessageId = null;

    _hintTimer?.cancel();
    _typewriterTimer?.cancel();

    _messages.add({
      'text': "Đã dừng câu trả lời.",
      'isUser': false,
      'time': DateTime.now().toIso8601String(),
      'status': 'done',
      'intent': 'ERROR_NOTIFY',
    });

    _isAutoScroll = true;
    notifyListeners();
    scrollToBottom();

    if (msgIdToHide != null) {
      ChatSessionService.hideMessage(
        sessionId: sessionId,
        messageId: msgIdToHide,
      );
    }
  }

  void _handleConnectionFailureInChat() {
    _messages.add({
      'text': _connectionErrorMessage,
      'isUser': false,
      'time': DateTime.now().toIso8601String(),
      'status': 'done',
      'intent': 'ERROR_NOTIFY',
    });
    _currentState = ChatState.idle;
    _hintTimer?.cancel();
    _currentRequestId = null;
    notifyListeners();
    scrollToBottom();
  }

  void _setChatState(ChatState newState) {
    _currentState = newState;
    if (newState == ChatState.thinking) {
      _startHintTimer();
    } else {
      _hintTimer?.cancel();
    }
    notifyListeners();
  }

  void _startHintTimer() {
    _hintIndex = 0;
    _hintTimer?.cancel();
    _hintTimer = Timer.periodic(const Duration(seconds: 13), (timer) {
      if (_hintIndex < processingHints.length - 2) {
        _hintIndex++;
        notifyListeners();
      }
    });
  }

  void _addEmptyAiMessage() {
    _messages.add({
      'text': '',
      'isUser': false,
      'time': DateTime.now().toIso8601String(),
      'status': 'streaming',
      'intent': null,
    });
    notifyListeners();
  }

  void _startTypewriter() {
    _typewriterTimer?.cancel();
    _typewriterTimer =
        Timer.periodic(const Duration(milliseconds: 70), (timer) {
      if (_currentRequestId == null) {
        timer.cancel();
        return;
      }

      if (_messages.isEmpty || _messages.last['isUser']) return;

      String displayedText = _messages.last['text'];
      int bufferLength = _aiResponseBuffer.length;

      if (displayedText.length < bufferLength) {
        int diff = bufferLength - displayedText.length;
        int step = (diff > 50) ? 5 : (diff > 20 ? 2 : 1);
        int nextLength = displayedText.length + step;
        if (nextLength > bufferLength) nextLength = bufferLength;
        _messages.last['text'] = _aiResponseBuffer.substring(0, nextLength);
        notifyListeners();
        if (_isAutoScroll) scrollToBottom();
      } else if (_isApiDone) {
        timer.cancel();
        _fastForwardHintsAndFinish();
      }
    });
  }

  Future<void> _fastForwardHintsAndFinish() async {
    _hintTimer?.cancel();
    if (_currentRequestId == null) return;

    int targetIndex = processingHints.length - 1;
    while (_hintIndex < targetIndex) {
      if (_currentRequestId == null) return;
      await Future.delayed(const Duration(milliseconds: 100));
      _hintIndex++;
      notifyListeners();
    }

    if (_currentRequestId != null) {
      await Future.delayed(const Duration(milliseconds: 500));
      _finalizeAiResponse();
    }
  }

  void _finalizeAiResponse() {
    if (_currentRequestId == null) return;

    if (_messages.isNotEmpty && !_messages.last['isUser']) {
      _messages.last['status'] = 'done';
      _messages.last['text'] = _aiResponseBuffer;
    }

    _setChatState(ChatState.completed);
    _typewriterTimer?.cancel();

    // Lưu tin nhắn AI lên server
    ChatSessionService.saveMessage(
      sessionId: _currentSessionId,
      text: _messages.last['text'],
      isUser: false,
      intent: _messages.last['intent'],
    );

    _currentRequestId = null;
    notifyListeners();

    Future.delayed(const Duration(seconds: 1), () {
      _setChatState(ChatState.idle);
    });
  }

  void _checkAndUpdateTitle(String query) async {
    int index = _sessionHistory.indexWhere((s) => s['id'] == _currentSessionId);
    if (index != -1 && _sessionHistory[index]['title'] == 'Cuộc trò chuyện mới') {
      String newTitle =
          query.length > 30 ? "${query.substring(0, 30)}..." : query;
      final success = await ChatSessionService.updateSessionTitle(
        sessionId: _currentSessionId,
        title: newTitle,
      );
      if (success) {
        _sessionHistory[index]['title'] = newTitle;
        notifyListeners();
      }
    }
  }

  // Chọn một session từ sidebar
  Future<void> selectSession(String sessionId) async {
    if (_currentState == ChatState.thinking ||
        _currentState == ChatState.streaming) {
      cancelRequest();
      await Future.delayed(const Duration(milliseconds: 50));
    }

    _typewriterTimer?.cancel();
    _hintTimer?.cancel();
    _aiResponseBuffer = '';
    _currentUserMessageId = null;

    _currentSessionId = sessionId;
    _showScrollToBottom = false;
    _isAutoScroll = true;
    _currentState = ChatState.idle;
    _messages.clear();
    notifyListeners();

    await _loadMessages();
  }

  // Tạo cuộc trò chuyện mới
  Future<void> createNewSession() async {
    if (_currentState == ChatState.thinking ||
        _currentState == ChatState.streaming) {
      cancelRequest();
    }

    if (_currentSessionId.isNotEmpty && _messages.isEmpty) {
      return;
    }

    final newSession = await ChatSessionService.createNewSession();
    if (newSession != null) {
      _typewriterTimer?.cancel();
      _hintTimer?.cancel();
      _aiResponseBuffer = '';
      _currentUserMessageId = null;

      _currentSessionId = newSession['id'].toString();
      _messages.clear();
      _showScrollToBottom = false;
      _currentState = ChatState.idle;

      _sessionHistory.insert(0, {
        'id': newSession['id'].toString(),
        'title': newSession['title'] ?? 'Cuộc trò chuyện mới',
        'updatedAt': newSession['updatedAt'],
      });

      if (_sessionHistory.length > 6) {
        _sessionHistory.removeLast();
      }
      notifyListeners();
    }
  }

  // Xóa session
  Future<void> deleteSession(String sessionId) async {
    final success = await ChatSessionService.deleteSession(sessionId);
    if (success) {
      _sessionHistory.removeWhere((item) => item['id'] == sessionId);
      notifyListeners();
      await _loadSessionHistory();
    }
  }

  // Lấy 5 cặp hỏi-đáp gần nhất để làm ngữ cảnh
  List<Map<String, String>> _getRecentHistory() {
    List<Map<String, String>> tempHistory = [];
    Set<String> seenSignatures = {};

    int index = _messages.length - 1;
    bool foundAnchor = false;
    int ragCount = 0;

    String createSignature(String u, String a) => "${u.trim()}|${a.trim()}";

    while (index > 0) {
      final aiMsg = _messages[index];
      if (aiMsg['isUser'] == false) {
        final userMsg = _messages[index - 1];
        if (userMsg['isUser'] == true) {
          final String aiText = aiMsg['text']?.toString() ?? "";
          final String userText = userMsg['text']?.toString() ?? "";
          final String status = aiMsg['status']?.toString() ?? "";
          final String intent = aiMsg['intent']?.toString() ?? "";

          if (intent == 'ERROR_NOTIFY') {
            index--;
            continue;
          }

          bool shouldAdd = false;
          if (!foundAnchor) {
            if (status == 'done') {
              shouldAdd = true;
              foundAnchor = true;
            }
          } else if (ragCount < 5) {
            if (status == 'done' && intent == 'RAG_REQUIRED') {
              shouldAdd = true;
              ragCount++;
            }
          }

          if (shouldAdd) {
            String signature = createSignature(userText, aiText);
            if (!seenSignatures.contains(signature)) {
              seenSignatures.add(signature);
              tempHistory.add({"role": "AI", "content": aiText});
              tempHistory.add({"role": "User", "content": userText});
              index -= 2;
              continue;
            } else {
              if (foundAnchor && ragCount > 0 && intent == 'RAG_REQUIRED') {
                ragCount--;
              }
            }
          }
        }
      }
      index--;
    }
    return tempHistory.reversed.toList();
  }

  void _handleScroll() {
    if (!scrollController.hasClients) return;
    final maxScroll = scrollController.position.maxScrollExtent;
    final currentScroll = scrollController.position.pixels;
    final isAtBottom = maxScroll - currentScroll <= 150;

    if (isAtBottom) {
      if (!_isAutoScroll) _isAutoScroll = true;
      if (_showScrollToBottom) {
        _showScrollToBottom = false;
        notifyListeners();
      }
    } else {
      if (_isAutoScroll) _isAutoScroll = false;
      if (!_showScrollToBottom) {
        _showScrollToBottom = true;
        notifyListeners();
      }
    }
  }

  // Cuộn xuống đáy khi mở trang hoặc đổi session
  void jumpToBottomInstantly() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scrollController.hasClients) return;

      void step(int attemptsLeft) {
        if (!scrollController.hasClients) return;
        final maxExtent = scrollController.position.maxScrollExtent;
        if (scrollController.position.pixels < maxExtent) {
          scrollController.jumpTo(maxExtent);
        }
        if (attemptsLeft > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            step(attemptsLeft - 1);
          });
        }
      }

      step(5);
    });
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients && _isAutoScroll) {
        scrollController
            .animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        )
            .then((_) {
          if (scrollController.hasClients &&
              _isAutoScroll &&
              scrollController.position.pixels <
                  scrollController.position.maxScrollExtent) {
            scrollController.jumpTo(scrollController.position.maxScrollExtent);
          }
        });
      }
    });
  }

  void jumpToBottom() {
    _isAutoScroll = true;
    if (!scrollController.hasClients) return;

    scrollController
        .animateTo(
      scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    )
        .then((_) {
      // Bù cuộn nốt sau khi các widget Markdown đã được render hoàn chỉnh, tránh trắng màn hình
      if (scrollController.hasClients &&
          scrollController.position.pixels <
              scrollController.position.maxScrollExtent) {
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _typewriterTimer?.cancel();
    scrollController.dispose();
    textController.dispose();
    focusNode.dispose();
    super.dispose();
  }
}

