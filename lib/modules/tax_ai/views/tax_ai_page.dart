import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// --- QUẢN LÝ TRẠNG THÁI HỆ THỐNG ---
enum ChatState { idle, thinking, streaming, completed, error }

class ChatAiPage extends StatefulWidget {
  const ChatAiPage({super.key});

  @override
  State<ChatAiPage> createState() => _ChatAiPageState();
}

class _ChatAiPageState extends State<ChatAiPage> with TickerProviderStateMixin {
  // Controllers
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  // Logic States
  ChatState _currentState = ChatState.idle;
  final List<Map<String, dynamic>> _messages = [];
  bool _isAutoScroll = true;
  bool _showScrollToBottom = false;
  bool _showHistory = false;
  bool _isLoading = true;

  // --- VARIABLES CHO HIỆU ỨNG NHẢ CHỮ (TYPEWRITER) ---
  String _aiResponseBuffer = ''; // Kho chứa dữ liệu thô từ Server
  bool _isApiDone = false; // Đánh dấu khi Server đã gửi xong toàn bộ
  Timer? _typewriterTimer; // Timer chịu trách nhiệm hiển thị từng chữ

  // Firebase
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // WebSocket
  WebSocketChannel? _channel;
  StreamSubscription? _streamSubscription;
  String get _wsUrl => dotenv.env['WS_URL'] ?? 'ws://10.0.2.2:8686/ws/chat';

  // AI Processing Feedback
  Timer? _hintTimer;
  int _hintIndex = 0;
  final List<String> _processingHints = [
    "Đang tiếp nhận câu hỏi...",
    "Đang phân tích ngữ cảnh...",
    "Đang tìm kiếm thông tin...",
    "Đang xây dựng câu trả lời...",
    "Đang hoàn tất nội dung..."
  ];

  // Speech to Text
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;

  // Session
  String _currentSessionId = '';
  List<Map<String, dynamic>> _sessionHistory = [];

  @override
  void initState() {
    super.initState();
    _initChat();
    _scrollController.addListener(_handleScroll);
  }

  // --- LOGIC KẾT NỐI & XỬ LÝ DỮ LIỆU ---

  Future<void> _initChat() async {
    await _initSpeech();
    await _loadSessionHistory();
    _connectWebSocket();
  }

  void _connectWebSocket() {
    try {
      final apiKey = dotenv.env['API_KEY'] ?? '';
      _channel = IOWebSocketChannel.connect(
        Uri.parse(_wsUrl),
        headers: {'x-api-key': apiKey},
        connectTimeout: const Duration(seconds: 5),
      );

      _streamSubscription = _channel?.stream.listen(
        (data) => _onDataReceived(data),
        onError: (err) => _handleSocketError(err),
        onDone: () => _reconnectWebSocket(),
      );
    } catch (e) {
      _setChatState(ChatState.error);
    }
  }

  // --- LOGIC TIMER HINT ---

  void _startHintTimer() {
    _hintIndex = 0;
    _hintTimer?.cancel();
    _hintTimer = Timer.periodic(const Duration(seconds: 13), (timer) {
      if (_hintIndex < _processingHints.length - 2) {
        setState(() => _hintIndex++);
      }
    });
  }

  // --- LOGIC TYPEWRITER (NHẢ CHỮ) ---

  void _startTypewriter() {
    _typewriterTimer?.cancel();
    _typewriterTimer =
        Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (!mounted) {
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

  void _onDataReceived(dynamic data) async {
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
        _aiResponseBuffer += decoded['response'].toString();
      }

      if (decoded['status'] == 'done') {
        if (mounted && _messages.isNotEmpty && !_messages.last['isUser']) {
          _messages.last['intent'] = decoded['intent'];
        }
        _isApiDone = true;
      }
    } catch (e) {
      _aiResponseBuffer += rawString;
    }
  }

  Future<void> _fastForwardHintsAndFinish() async {
    _hintTimer?.cancel();
    int targetIndex = _processingHints.length - 1;

    while (_hintIndex < targetIndex) {
      if (!mounted) return;
      await Future.delayed(const Duration(milliseconds: 100));
      setState(() {
        _hintIndex++;
      });
    }

    if (mounted) {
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
    setState(() {
      if (_messages.isNotEmpty && !_messages.last['isUser']) {
        _messages.last['status'] = 'done';
        _messages.last['text'] = _aiResponseBuffer;
      }
    });

    _setChatState(ChatState.completed);
    _typewriterTimer?.cancel();
    _saveMessage(_messages.last['text'], false);

    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) _setChatState(ChatState.idle);
    });
  }

  // --- XỬ LÝ LAYOUT & CUỘN ---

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

  // --- FIREBASE LOGIC ---

  String _getUserId() => _auth.currentUser?.uid ?? 'anonymous';

  Future<void> _loadSessionHistory() async {
    try {
      final userId = _getUserId();
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('chat_sessions')
          .where('status', isEqualTo: 0)
          .orderBy('updatedAt', descending: true)
          .limit(5)
          .get();

      setState(() {
        _sessionHistory = snapshot.docs
            .map((doc) => {
                  'id': doc.id,
                  'title': doc.data()['title'] ?? 'Cuộc trò chuyện mới',
                  'updatedAt': doc.data()['updatedAt'],
                })
            .toList();
        _isLoading = false;
      });

      if (_sessionHistory.isNotEmpty) {
        bool currentExists =
            _sessionHistory.any((s) => s['id'] == _currentSessionId);
        if (!currentExists || _currentSessionId.isEmpty) {
          _currentSessionId = _sessionHistory.first['id'];
          await _loadMessages();
        }
      } else {
        await _createNewSession();
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadMessages() async {
    final userId = _getUserId();
    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('chat_sessions')
        .doc(_currentSessionId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .get();

    setState(() {
      _messages.clear();
      _messages.addAll(snapshot.docs.map((doc) => {
            'text': doc.data()['text'],
            'isUser': doc.data()['isUser'],
            'time': (doc.data()['timestamp'] as Timestamp)
                .toDate()
                .toIso8601String(),
            'status': 'done',
            'intent': doc.data()['intent']
          }));

      _showScrollToBottom = false;
      _isAutoScroll = true;
    });

    _scrollToBottom();
  }

  // --- CẬP NHẬT: Logic đặt tiêu đề tự động ---
  Future<void> _saveMessage(String text, bool isUser) async {
    final userId = _getUserId();
    final now = Timestamp.now();

    // Lưu tin nhắn
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('chat_sessions')
        .doc(_currentSessionId)
        .collection('messages')
        .add({
      'text': text,
      'isUser': isUser,
      'timestamp': now,
      'intent':
          !isUser && _messages.isNotEmpty ? _messages.last['intent'] : null
    });

    // Cập nhật 'updatedAt'
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('chat_sessions')
        .doc(_currentSessionId)
        .update({'updatedAt': now});

    // LOGIC ĐẶT TIÊU ĐỀ: Nếu là tin nhắn User và là tin đầu tiên
    if (isUser) {
      int index =
          _sessionHistory.indexWhere((s) => s['id'] == _currentSessionId);
      if (index != -1) {
        // Kiểm tra xem tiêu đề hiện tại có phải mặc định không
        if (_sessionHistory[index]['title'] == 'Cuộc trò chuyện mới') {
          // Cắt ngắn tiêu đề nếu quá dài
          String newTitle =
              text.length > 30 ? "${text.substring(0, 30)}..." : text;

          // Cập nhật Firebase
          await _firestore
              .collection('users')
              .doc(userId)
              .collection('chat_sessions')
              .doc(_currentSessionId)
              .update({'title': newTitle});

          // Cập nhật UI ngay lập tức
          setState(() {
            _sessionHistory[index]['title'] = newTitle;
          });
        }
      }
    }
  }

  // --- CẬP NHẬT: Fix Bug tạo mới không hiện trong lịch sử ---
  Future<void> _createNewSession() async {
    final userId = _getUserId();
    final now = Timestamp.now();

    // Tạo trên Firebase
    final doc = await _firestore
        .collection('users')
        .doc(userId)
        .collection('chat_sessions')
        .add({
      'title': 'Cuộc trò chuyện mới',
      'createdAt': now,
      'updatedAt': now,
      'status': 0,
    });

    setState(() {
      _currentSessionId = doc.id;
      _messages.clear();
      _showHistory = false;
      _showScrollToBottom = false;

      // CHÈN NGAY VÀO LIST CỤC BỘ ĐỂ HIGHLIGHT VÀ HIỆN LÊN ĐẦU
      _sessionHistory.insert(0, {
        'id': doc.id,
        'title': 'Cuộc trò chuyện mới',
        'updatedAt': now,
      });

      // Giữ danh sách không quá dài nếu muốn (tuỳ chọn)
      if (_sessionHistory.length > 6) {
        _sessionHistory.removeLast();
      }
    });
  }

  Future<void> _softDeleteSession(String sessionId) async {
    final userId = _getUserId();

    await _firestore
        .collection('users')
        .doc(userId)
        .collection('chat_sessions')
        .doc(sessionId)
        .update({'status': 1});

    setState(() {
      _sessionHistory.removeWhere((item) => item['id'] == sessionId);
    });

    _loadSessionHistory();

    if (_currentSessionId == sessionId) {
      await Future.delayed(const Duration(milliseconds: 200));
      if (_sessionHistory.isNotEmpty) {
        _currentSessionId = _sessionHistory.first['id'];
        _loadMessages();
      } else {
        _createNewSession();
      }
    }
  }

  void _sendMessage() async {
    if (_controller.text.trim().isEmpty || _currentState != ChatState.idle) {
      return;
    }
    final query = _controller.text.trim();
    _controller.clear();
    _focusNode.unfocus();

    setState(() {
      _messages.add({
        'text': query,
        'isUser': true,
        'time': DateTime.now().toIso8601String()
      });
      _isAutoScroll = true;
    });
    _scrollToBottom();
    _setChatState(ChatState.thinking);

    try {
      await _saveMessage(query, true);
      final historyList = _getRecentHistory();

      final payload = {
        'user_id': _getUserId(),
        'query': query,
        'history': historyList,
      };

      final jsonPayload = json.encode(payload);
      _channel?.sink.add(jsonPayload);
    } catch (e) {
      _setChatState(ChatState.error);
    }
  }

  List<Map<String, String>> _getRecentHistory() {
    List<Map<String, String>> history = [];
    int pairCount = 0;
    for (int i = _messages.length - 2; i >= 1; i--) {
      var aiMsg = _messages[i];
      bool isValidAiResponse = (aiMsg['isUser'] == false) &&
          (aiMsg['status'] == 'done') &&
          (aiMsg['intent'] == 'RAG_REQUIRED');

      if (isValidAiResponse) {
        var userMsg = _messages[i - 1];
        if (userMsg['isUser'] == true) {
          String aiContent = aiMsg['text']?.toString() ?? "";
          String userContent = userMsg['text']?.toString() ?? "";
          history.add({"role": "AI", "content": aiContent});
          history.add({"role": "User", "content": userContent});
          pairCount++;
          i--;
        }
      }
      if (pairCount >= 5) break;
    }
    return history.reversed.toList();
  }

  // --- GIAO DIỆN CHÍNH ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 0),
                  child: _buildMessageList(),
                ),
              ),
              _buildStatusIndicator(),
              _buildInputArea(),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              color: Colors.white,
              child: SafeArea(
                top: false,
                bottom: false,
                child: Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(bottom: BorderSide(color: Colors.black12)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.menu_open_rounded,
                            color: Colors.blueAccent, size: 28),
                        onPressed: () => setState(() => _showHistory = true),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_box_outlined,
                            color: Colors.blueAccent, size: 28),
                        onPressed: _createNewSession,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_showHistory) _buildHistoryOverlay(),
          if (_showScrollToBottom) _buildJumpToBottomButton(),
        ],
      ),
    );
  }

  Widget _buildMessageList() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_messages.isEmpty) return _buildEmptyState();

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(top: 0, left: 16, right: 16, bottom: 20),
      itemCount: _messages.length,
      itemBuilder: (context, index) => _buildMessageBubble(_messages[index]),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg) {
    final bool isUser = msg['isUser'];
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
                color: isUser ? Colors.blueAccent : const Color(0xFFF1F3F4),
                borderRadius: BorderRadius.circular(16),
              ),
              child: isUser
                  ? Text(msg['text'],
                      style: const TextStyle(color: Colors.white, fontSize: 15))
                  : MarkdownBody(
                      data: displayText,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet(
                        p: const TextStyle(
                            color: Colors.black87, fontSize: 15, height: 1.5),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusIndicator() {
    if (_currentState != ChatState.thinking) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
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
    );
  }

  Widget _buildInputArea() {
    final bool isBlocked = _currentState == ChatState.thinking ||
        _currentState == ChatState.streaming;

    return Container(
      padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).padding.bottom + 50),
      decoration: BoxDecoration(
        color: Colors.white,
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
                      enabled: !isBlocked,
                      decoration: const InputDecoration(
                          hintText: "Nhập tin nhắn...",
                          border: InputBorder.none),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.mic_none, color: Colors.grey.shade600),
                    onPressed: isBlocked ? null : _toggleListening,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: isBlocked ? null : _sendMessage,
            child: CircleAvatar(
              radius: 22,
              backgroundColor:
                  isBlocked ? Colors.grey.shade300 : Colors.blueAccent,
              child: const Icon(Icons.send, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJumpToBottomButton() {
    return Positioned(
      bottom: MediaQuery.of(context).padding.bottom + 100,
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

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_outlined, size: 50, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text("Bắt đầu cuộc trò chuyện mới về thuế",
              style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildHistoryOverlay() {
    return GestureDetector(
      onTap: () => setState(() => _showHistory = false),
      child: Container(
        color: Colors.black54,
        child: Row(
          children: [
            Container(
              width: MediaQuery.of(context).size.width * 0.8,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                    topRight: Radius.circular(20),
                    bottomRight: Radius.circular(20)),
              ),
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          const Icon(Icons.history,
                              color: Colors.blueAccent, size: 28),
                          const SizedBox(width: 12),
                          const Text("Lịch sử trò chuyện",
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87)),
                          const Spacer(),
                          IconButton(
                              onPressed: () =>
                                  setState(() => _showHistory = false),
                              icon: const Icon(Icons.close))
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: _sessionHistory.isEmpty
                          ? const Center(child: Text("Chưa có lịch sử"))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              itemCount: _sessionHistory.length,
                              itemBuilder: (context, index) {
                                final s = _sessionHistory[index];
                                final isSelected = _currentSessionId == s['id'];

                                return Dismissible(
                                  key: Key(s['id']),
                                  direction: DismissDirection.endToStart,
                                  background: Container(
                                    margin:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    padding: const EdgeInsets.only(right: 20),
                                    alignment: Alignment.centerRight,
                                    color: Colors.redAccent,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: const [
                                        Text("Xóa",
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold)),
                                        SizedBox(width: 8),
                                        Icon(Icons.delete_outline,
                                            color: Colors.white),
                                      ],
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
                                          ? Colors.blue.withOpacity(0.1)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                      border: isSelected
                                          ? Border.all(
                                              color: Colors.blueAccent
                                                  .withOpacity(0.3))
                                          : null,
                                    ),
                                    child: ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 4),
                                      leading: CircleAvatar(
                                        radius: 18,
                                        backgroundColor: isSelected
                                            ? Colors.blueAccent
                                            : Colors.grey.shade200,
                                        child: Icon(Icons.chat_bubble_outline,
                                            size: 18,
                                            color: isSelected
                                                ? Colors.white
                                                : Colors.grey),
                                      ),
                                      title: Text(
                                        s['title'],
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontWeight: isSelected
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                            color: isSelected
                                                ? Colors.blueAccent
                                                : Colors.black87),
                                      ),
                                      onTap: () {
                                        setState(() {
                                          _currentSessionId = s['id'];
                                          _showHistory = false;
                                          _showScrollToBottom = false;
                                          _isAutoScroll = true;
                                        });
                                        _loadMessages();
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
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Future<void> _initSpeech() async => await _speech.initialize();

  Future<void> _toggleListening() async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
            onResult: (val) =>
                setState(() => _controller.text = val.recognizedWords));
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  void _handleSocketError(dynamic err) => _reconnectWebSocket();

  void _reconnectWebSocket() {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) _connectWebSocket();
    });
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
    super.dispose();
  }
}
