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

  void _onDataReceived(dynamic data) {
    try {
      final decoded = json.decode(data.toString());
      if (_currentState == ChatState.thinking) {
        _setChatState(ChatState.streaming);
        _addEmptyAiMessage();
      }
      if (decoded['response'] != null) {
        _updateLastAiMessage(decoded['response'].toString());
      }
      if (decoded['status'] == 'done') {
        _finalizeAiResponse();
      }
    } catch (e) {
      if (_currentState == ChatState.thinking) {
        _setChatState(ChatState.streaming);
        _addEmptyAiMessage();
      }
      _updateLastAiMessage(data.toString());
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

  void _startHintTimer() {
    _hintIndex = 0;
    _hintTimer?.cancel();
    _hintTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      setState(() => _hintIndex = (_hintIndex + 1) % _processingHints.length);
    });
  }

  void _addEmptyAiMessage() {
    setState(() {
      _messages.add({
        'text': '',
        'isUser': false,
        'time': DateTime.now().toIso8601String(),
      });
    });
  }

  void _updateLastAiMessage(String chunk) {
    if (_messages.isNotEmpty && !_messages.last['isUser']) {
      setState(() {
        _messages.last['text'] += chunk;
      });
      if (_isAutoScroll) _scrollToBottom();
    }
  }

  void _finalizeAiResponse() {
    _setChatState(ChatState.completed);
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
        _currentSessionId = _sessionHistory.first['id'];
        await _loadMessages();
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
          }));
    });
    _scrollToBottom();
  }

  Future<void> _saveMessage(String text, bool isUser) async {
    final userId = _getUserId();
    final now = Timestamp.now();
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('chat_sessions')
        .doc(_currentSessionId)
        .collection('messages')
        .add({'text': text, 'isUser': isUser, 'timestamp': now});
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('chat_sessions')
        .doc(_currentSessionId)
        .update({'updatedAt': now});
  }

  Future<void> _createNewSession() async {
    final userId = _getUserId();
    final now = Timestamp.now();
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
    });
  }

  // --- HÀNH ĐỘNG NGƯỜI DÙNG ---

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
      _channel?.sink.add(json.encode({
        'user_id': _getUserId(),
        'query': query,
        'history': _getRecentHistory(),
      }));
    } catch (e) {
      _setChatState(ChatState.error);
    }
  }

  List<Map<String, String>> _getRecentHistory() {
    return _messages.reversed
        .take(6)
        .map((m) => {
              'role': m['isUser'] ? 'user' : 'assistant',
              'content': m['text'].toString(),
            })
        .toList()
        .reversed
        .cast<Map<String, String>>()
        .toList();
  }

  // --- GIAO DIỆN CHÍNH ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // LỚP 1: Nội dung Chat
          Column(
            children: [
              Expanded(
                child: Padding(
                  // QUAN TRỌNG: Chừa khoảng trống 60px ở trên đầu để không bị Header che
                  padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 0),
                  child: _buildMessageList(),
                ),
              ),
              _buildStatusIndicator(),
              _buildInputArea(),
            ],
          ),

          // LỚP 2: Header Tự Chế (Sát trần, chứa 2 nút)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              color: Colors.white, // Nền trắng để che nội dung khi cuộn
              child: SafeArea(
                top: false, // Thêm dòng này để không chừa khoảng top
                bottom: false,
                child: Container(
                  height: 60, // Chiều cao cố định cho header
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                        bottom: BorderSide(
                            color: Colors.black12)), // Đường kẻ mờ ngăn cách
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Nút Lịch Sử
                      IconButton(
                        icon: const Icon(Icons.menu_open_rounded,
                            color: Colors.blueAccent, size: 28),
                        onPressed: () => setState(() => _showHistory = true),
                      ),
                      // Tiêu đề nhỏ (Tùy chọn, nếu không thích có thể xóa Text này)

                      // Nút Chat Mới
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

          // LỚP 3: Overlay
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
      // Padding top = 0 vì đã padding ở container cha rồi
      padding: const EdgeInsets.only(top: 0, left: 16, right: 16, bottom: 20),
      itemCount: _messages.length,
      itemBuilder: (context, index) => _buildMessageBubble(_messages[index]),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg) {
    final bool isUser = msg['isUser'];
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
                      data: msg['text'],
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
              width: MediaQuery.of(context).size.width * 0.75,
              color: Colors.white,
              child: SafeArea(
                child: Column(
                  children: [
                    Container(
                        height: 60,
                        alignment: Alignment.center,
                        child: const Text("Lịch sử trò chuyện",
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold))),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _sessionHistory.length,
                        itemBuilder: (context, index) {
                          final s = _sessionHistory[index];
                          return ListTile(
                            title: Text(s['title'], maxLines: 1),
                            selected: _currentSessionId == s['id'],
                            onTap: () {
                              setState(() {
                                _currentSessionId = s['id'];
                                _showHistory = false;
                              });
                              _loadMessages();
                            },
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
    _streamSubscription?.cancel();
    _channel?.sink.close();
    _scrollController.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }
}
