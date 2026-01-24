import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatAiPage extends StatefulWidget {
  const ChatAiPage({super.key});

  @override
  State<ChatAiPage> createState() => _ChatAiPageState();
}

class _ChatAiPageState extends State<ChatAiPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _messages = [];
  final FocusNode _focusNode = FocusNode();

  // Firebase
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Speech to Text
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _isTyping = false;
  bool _isKeyboardVisible = false;

  // Session Management
  String _currentSessionId = '';
  List<Map<String, dynamic>> _sessionHistory = [];
  bool _showHistory = false;
  bool _isLoading = true;
  bool _showScrollToBottom = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();
    _loadSessionHistory();

    // Lắng nghe khi keyboard xuất hiện/ẩn
    _focusNode.addListener(() {
      setState(() {
        _isKeyboardVisible = _focusNode.hasFocus;
      });

      // Scroll xuống khi mở bàn phím
      if (_focusNode.hasFocus && _messages.isNotEmpty) {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (_scrollController.hasClients && mounted) {
            final maxScroll = _scrollController.position.maxScrollExtent;
            if (maxScroll > 0) {
              _scrollController.animateTo(
                maxScroll,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          }
        });
      }
    });

    // Lắng nghe scroll để hiện/ẩn button "scroll to bottom"
    _scrollController.addListener(() {
      if (_scrollController.hasClients) {
        final isAtBottom = _scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 100;

        if (isAtBottom && _showScrollToBottom) {
          setState(() {
            _showScrollToBottom = false;
          });
        } else if (!isAtBottom &&
            !_showScrollToBottom &&
            _messages.isNotEmpty) {
          setState(() {
            _showScrollToBottom = true;
          });
        }
      }
    });
  }

  // Khởi tạo Speech to Text
  Future<void> _initSpeech() async {
    await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          setState(() => _isListening = false);
        }
      },
      onError: (error) {
        setState(() => _isListening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: ${error.errorMsg}')),
        );
      },
    );
  }

  // Lấy User ID
  String _getUserId() {
    final user = _auth.currentUser;
    if (user != null) {
      return user.uid;
    }
    return 'anonymous';
  }

  // Load danh sách session từ Firebase
  Future<void> _loadSessionHistory() async {
    try {
      final userId = _getUserId();

      final querySnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('chat_sessions')
          .where('status', isEqualTo: 0)
          .orderBy('updatedAt', descending: true)
          .get();

      setState(() {
        _sessionHistory = querySnapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'title': data['title'] ?? 'Cuộc trò chuyện mới',
            'createdAt': data['createdAt'] ?? Timestamp.now(),
            'updatedAt': data['updatedAt'] ?? Timestamp.now(),
            'status': data['status'] ?? 0,
          };
        }).toList();
        _isLoading = false;
      });

      if (_sessionHistory.isEmpty) {
        await _createNewSession();
      } else {
        _currentSessionId = _sessionHistory.first['id'];
        await _loadCurrentSession();
      }
    } catch (e) {
      print('Lỗi load session history: $e');
      setState(() => _isLoading = false);
    }
  }

  // Tạo session mới
  Future<void> _createNewSession() async {
    try {
      final userId = _getUserId();
      final now = Timestamp.now();

      final docRef = await _firestore
          .collection('users')
          .doc(userId)
          .collection('chat_sessions')
          .add({
        'title': 'Cuộc trò chuyện mới',
        'createdAt': now,
        'updatedAt': now,
        'status': 0,
      });

      _currentSessionId = docRef.id;

      setState(() {
        _messages.clear();
        _sessionHistory.insert(0, {
          'id': _currentSessionId,
          'title': 'Cuộc trò chuyện mới',
          'createdAt': now,
          'updatedAt': now,
          'status': 0,
        });
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã tạo cuộc trò chuyện mới')),
      );
    } catch (e) {
      print('Lỗi tạo session: $e');
    }
  }

  // Load tin nhắn của session hiện tại
  Future<void> _loadCurrentSession() async {
    try {
      final userId = _getUserId();

      final querySnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('chat_sessions')
          .doc(_currentSessionId)
          .collection('messages')
          .orderBy('timestamp', descending: false)
          .get();

      setState(() {
        _messages.clear();
        _messages.addAll(querySnapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'text': data['text'] ?? '',
            'isUser': data['isUser'] ?? false,
            'time': (data['timestamp'] as Timestamp).toDate().toIso8601String(),
          };
        }).toList());
      });

      _scrollToBottom();
    } catch (e) {
      print('Lỗi load tin nhắn: $e');
    }
  }

  // Lưu tin nhắn vào Firebase
  Future<void> _saveMessage(String text, bool isUser) async {
    try {
      final userId = _getUserId();
      final now = Timestamp.now();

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
      });

      final sessionRef = _firestore
          .collection('users')
          .doc(userId)
          .collection('chat_sessions')
          .doc(_currentSessionId);

      final sessionDoc = await sessionRef.get();
      if (sessionDoc.exists) {
        final data = sessionDoc.data()!;
        if (data['title'] == 'Cuộc trò chuyện mới' && isUser) {
          final title = text.length > 30 ? '${text.substring(0, 30)}...' : text;
          await sessionRef.update({
            'title': title,
            'updatedAt': now,
          });

          final index =
              _sessionHistory.indexWhere((s) => s['id'] == _currentSessionId);
          if (index != -1) {
            setState(() {
              _sessionHistory[index]['title'] = title;
              _sessionHistory[index]['updatedAt'] = now;
            });
          }
        } else {
          await sessionRef.update({'updatedAt': now});
        }
      }
    } catch (e) {
      print('Lỗi lưu tin nhắn: $e');
    }
  }

  // Xóa session
  Future<void> _deleteSession(String sessionId) async {
    try {
      final userId = _getUserId();

      await _firestore
          .collection('users')
          .doc(userId)
          .collection('chat_sessions')
          .doc(sessionId)
          .update({'status': 1});

      setState(() {
        _sessionHistory.removeWhere((s) => s['id'] == sessionId);
      });

      if (sessionId == _currentSessionId) {
        if (_sessionHistory.isEmpty) {
          await _createNewSession();
        } else {
          await _switchSession(_sessionHistory.first['id']);
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa cuộc trò chuyện')),
      );
    } catch (e) {
      print('Lỗi xóa session: $e');
    }
  }

  // Chuyển sang session khác
  Future<void> _switchSession(String sessionId) async {
    setState(() {
      _currentSessionId = sessionId;
      _showHistory = false;
    });

    await _loadCurrentSession();
  }

  // Bắt đầu/Dừng nghe
  Future<void> _toggleListening() async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        setState(() => _isListening = true);
        await _speech.listen(
          onResult: (result) {
            setState(() {
              _controller.text = result.recognizedWords;
              _controller.selection = TextSelection.fromPosition(
                TextPosition(offset: _controller.text.length),
              );
            });
          },
          localeId: 'vi_VN',
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể sử dụng microphone')),
        );
      }
    } else {
      setState(() => _isListening = false);
      await _speech.stop();
    }
  }

  // Gửi tin nhắn
  void _sendMessage() async {
    if (_controller.text.trim().isEmpty) return;

    final userMessage = _controller.text.trim();

    // Tắt bàn phím ngay lập tức
    FocusScope.of(context).unfocus();

    setState(() {
      _messages.add({
        'text': userMessage,
        'isUser': true,
        'time': DateTime.now().toIso8601String(),
      });
      _isTyping = true;
    });

    _controller.clear();

    // Scroll đến tin nhắn vừa gửi
    Future.delayed(const Duration(milliseconds: 100), () {
      _scrollToBottom();
    });

    await _saveMessage(userMessage, true);

    Future.delayed(const Duration(milliseconds: 1500), () async {
      if (mounted) {
        final botResponse = _generateBotResponse(userMessage);

        setState(() {
          _messages.add({
            'text': botResponse,
            'isUser': false,
            'time': DateTime.now().toIso8601String(),
          });
          _isTyping = false;
        });
        _scrollToBottom();

        await _saveMessage(botResponse, false);
      }
    });
  }

  // Giả lập câu trả lời của bot
  String _generateBotResponse(String userMessage) {
    final lowerMessage = userMessage.toLowerCase();

    if (lowerMessage.contains('xin chào') ||
        lowerMessage.contains('chào') ||
        lowerMessage.contains('hello') ||
        lowerMessage.contains('hi')) {
      return 'Xin chào bạn! Rất vui được trò chuyện với bạn. Bạn cần tôi hỗ trợ điều gì?';
    } else if (lowerMessage.contains('tên') && lowerMessage.contains('gì')) {
      return 'Tôi là trợ lý AI thông minh, được tạo ra để hỗ trợ bạn mọi lúc mọi nơi!';
    } else if (lowerMessage.contains('thời tiết')) {
      return 'Hôm nay thời tiết khá đẹp, nhiệt độ khoảng 28-32°C. Trời nắng nhẹ, thích hợp cho các hoạt động ngoài trời.';
    } else if (lowerMessage.contains('cảm ơn') ||
        lowerMessage.contains('thank')) {
      return 'Không có gì! Tôi luôn sẵn sàng giúp đỡ bạn. Còn gì khác tôi có thể hỗ trợ không?';
    } else if (lowerMessage.contains('giờ') || lowerMessage.contains('time')) {
      final now = DateTime.now();
      return 'Bây giờ là ${now.hour}:${now.minute.toString().padLeft(2, '0')}. Chúc bạn có một ngày tuyệt vời!';
    } else if (lowerMessage.contains('bye') ||
        lowerMessage.contains('tạm biệt')) {
      return 'Tạm biệt! Hẹn gặp lại bạn. Chúc bạn một ngày tốt lành!';
    } else if (lowerMessage.contains('?')) {
      return 'Đây là một câu hỏi hay! Dựa trên những gì bạn hỏi, tôi nghĩ rằng bạn nên cân nhắc nhiều khía cạnh khác nhau. Bạn có muốn tôi giải thích chi tiết hơn không?';
    } else {
      return 'Tôi hiểu bạn đang nói về "$userMessage". Đây là một chủ đề thú vị! Tôi có thể giúp bạn tìm hiểu thêm về vấn đề này.';
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );

        // Ẩn button sau khi scroll xong
        setState(() {
          _showScrollToBottom = false;
        });
      }
    });
  }

  void _scrollToBottomInstantly() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      setState(() {
        _showScrollToBottom = false;
      });
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white,
              Color(0xFFF0F4FF),
              Color(0xFFFFF0F5),
            ],
          ),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white,
            Color(0xFFF0F4FF),
            Color(0xFFFFF0F5),
          ],
        ),
      ),
      child: Stack(
        children: [
          // Phần tin nhắn
          Column(
            children: [
              // Buttons menu và add
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.menu, size: 22),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          setState(() {
                            _showHistory = !_showHistory;
                          });
                        },
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.add, size: 22),
                        padding: EdgeInsets.zero,
                        onPressed: _createNewSession,
                      ),
                    ),
                  ],
                ),
              ),

              // ListView tin nhắn
              Expanded(
                child: Stack(
                  children: [
                    GestureDetector(
                      onTap: () {
                        FocusScope.of(context).unfocus();
                      },
                      child: _messages.isEmpty
                          ? Center(child: _buildAILogo())
                          : ListView.builder(
                              controller: _scrollController,
                              padding: EdgeInsets.only(
                                left: 16,
                                right: 16,
                                top: 8,
                                bottom: _isKeyboardVisible
                                    ? 120
                                    : 80, // Giảm padding
                              ),
                              itemCount: _messages.length + (_isTyping ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == _messages.length && _isTyping) {
                                  return _buildTypingIndicator();
                                }
                                final message = _messages[index];
                                return _buildMessageBubble(
                                  message['text'],
                                  message['isUser'],
                                  DateTime.parse(message['time']),
                                );
                              },
                            ),
                    ),

                    // Button "Xem tin nhắn mới nhất"
                    if (_showScrollToBottom)
                      Positioned(
                        bottom: 16,
                        right: 16,
                        child: Material(
                          elevation: 4,
                          borderRadius: BorderRadius.circular(24),
                          child: InkWell(
                            onTap: _scrollToBottomInstantly,
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.arrow_downward,
                                      size: 18, color: Colors.blue.shade700),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Tin nhắn mới',
                                    style: TextStyle(
                                      color: Colors.blue.shade700,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Thanh nhập liệu
              Padding(
                padding: const EdgeInsets.only(
                    left: 16, right: 16, bottom: 50, top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Icon(Icons.add, color: Colors.black54),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _controller,
                                focusNode: _focusNode,
                                maxLines: 5,
                                minLines: 1,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                                decoration: const InputDecoration(
                                  hintText: 'Nhập tin nhắn',
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding:
                                      EdgeInsets.symmetric(vertical: 8),
                                ),
                                onSubmitted: (_) => _sendMessage(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: _toggleListening,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Icon(
                                  _isListening
                                      ? Icons.mic
                                      : Icons.mic_none_rounded,
                                  color: _isListening
                                      ? Colors.red
                                      : Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: _sendMessage,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.send,
                            color: Colors.black87, size: 28),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Sidebar lịch sử
          if (_showHistory)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: MediaQuery.of(context).size.width * 0.75,
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Lịch sử trò chuyện',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              setState(() {
                                _showHistory = false;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _sessionHistory.length,
                        itemBuilder: (context, index) {
                          final session = _sessionHistory[index];
                          final isActive = session['id'] == _currentSessionId;

                          return Dismissible(
                            key: Key(session['id']),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: Colors.red,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 16),
                              child:
                                  const Icon(Icons.delete, color: Colors.white),
                            ),
                            confirmDismiss: (direction) async {
                              return await showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Xác nhận xóa'),
                                  content: const Text(
                                      'Bạn có chắc muốn xóa cuộc trò chuyện này?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Hủy'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Xóa',
                                          style: TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                ),
                              );
                            },
                            onDismissed: (_) {
                              _deleteSession(session['id']);
                            },
                            child: ListTile(
                              selected: isActive,
                              selectedTileColor: Colors.blue.shade50,
                              leading: const Icon(Icons.chat_bubble_outline),
                              title: Text(
                                session['title'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                _formatDate(session['updatedAt']),
                                style: const TextStyle(fontSize: 12),
                              ),
                              onTap: () {
                                _switchSession(session['id']);
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDate(Timestamp timestamp) {
    final date = timestamp.toDate();
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays == 0) {
      return 'Hôm nay';
    } else if (diff.inDays == 1) {
      return 'Hôm qua';
    } else if (diff.inDays < 7) {
      return '${diff.inDays} ngày trước';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  Widget _buildMessageBubble(String text, bool isUser, DateTime time) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.7,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isUser ? Colors.blue : Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15,
                color: isUser ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDot(),
                const SizedBox(width: 4),
                _buildDot(),
                const SizedBox(width: 4),
                _buildDot(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot() {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: Colors.grey.shade400,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildAILogo() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _waveBar(12, Colors.blueAccent),
        const SizedBox(width: 6),
        _waveBar(24, Colors.purpleAccent),
        const SizedBox(width: 6),
        _waveBar(35, Colors.orangeAccent),
        const SizedBox(width: 6),
        _waveBar(18, Colors.blue.shade300),
      ],
    );
  }

  Widget _waveBar(double height, Color color) {
    return Container(
      width: 8,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}
