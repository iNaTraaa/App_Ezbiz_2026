// import 'package:flutter/material.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;

// class ChatAiPage extends StatefulWidget {
//   const ChatAiPage({super.key});

//   @override
//   State<ChatAiPage> createState() => _ChatAiPageState();
// }

// class _ChatAiPageState extends State<ChatAiPage> {
//   final TextEditingController _controller = TextEditingController();

//   // Speech to Text
//   final stt.SpeechToText _speech = stt.SpeechToText();
//   bool _isListening = false;
//   String _lastWords = '';

//   @override
//   void initState() {
//     super.initState();
//     _initSpeech();
//   }

//   // Khởi tạo Speech to Text
//   Future<void> _initSpeech() async {
//     await _speech.initialize(
//       onStatus: (status) {
//         if (status == 'done' || status == 'notListening') {
//           setState(() => _isListening = false);
//         }
//       },
//       onError: (error) {
//         setState(() => _isListening = false);
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text('Lỗi: ${error.errorMsg}')),
//         );
//       },
//     );
//   }

//   // Bắt đầu/Dừng nghe
//   Future<void> _toggleListening() async {
//     if (!_isListening) {
//       bool available = await _speech.initialize();
//       if (available) {
//         setState(() => _isListening = true);
//         await _speech.listen(
//           onResult: (result) {
//             setState(() {
//               _lastWords = result.recognizedWords;
//               _controller.text = _lastWords;
//               // Đặt con trỏ ở cuối text
//               _controller.selection = TextSelection.fromPosition(
//                 TextPosition(offset: _controller.text.length),
//               );
//             });
//           },
//           localeId: 'vi_VN',
//           listenFor: const Duration(seconds: 30),
//           pauseFor: const Duration(seconds: 3),
//         );
//       } else {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Không thể sử dụng microphone')),
//         );
//       }
//     } else {
//       setState(() => _isListening = false);
//       await _speech.stop();
//     }
//   }

//   @override
//   void dispose() {
//     _speech.stop();
//     _controller.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       // Sử dụng Container để làm nền Gradient
//       body: Container(
//         width: double.infinity,
//         height: double.infinity,
//         decoration: const BoxDecoration(
//           gradient: LinearGradient(
//             begin: Alignment.topCenter,
//             end: Alignment.bottomCenter,
//             colors: [
//               Colors.white,
//               Color(0xFFF0F4FF), // Màu xanh nhạt
//               Color(0xFFFFF0F5), // Màu hồng nhạt vùng dưới
//             ],
//           ),
//         ),
//         child: SafeArea(
//           child: Column(
//             children: [
//               // Phần thân giữa: Logo AI/Sóng âm
//               Expanded(
//                 child: Center(
//                   child: _buildAILogo(),
//                 ),
//               ),

//               // Thanh nhập liệu phía dưới
//               Padding(
//                 padding:
//                     const EdgeInsets.symmetric(horizontal: 16, vertical: 50),
//                 child: Row(
//                   crossAxisAlignment: CrossAxisAlignment.end,
//                   children: [
//                     // Ô nhập tin nhắn
//                     Expanded(
//                       child: Container(
//                         padding: const EdgeInsets.symmetric(
//                             horizontal: 12, vertical: 8),
//                         decoration: BoxDecoration(
//                           color: Colors.grey.withOpacity(0.1),
//                           borderRadius: BorderRadius.circular(24),
//                         ),
//                         child: Row(
//                           crossAxisAlignment: CrossAxisAlignment.end,
//                           children: [
//                             const Padding(
//                               padding: EdgeInsets.only(bottom: 8),
//                               child: Icon(Icons.add, color: Colors.black54),
//                             ),
//                             const SizedBox(width: 8),
//                             Expanded(
//                               child: TextField(
//                                 controller: _controller,
//                                 maxLines: 5,
//                                 minLines: 1,
//                                 keyboardType: TextInputType.multiline,
//                                 textInputAction: TextInputAction.newline,
//                                 decoration: const InputDecoration(
//                                   hintText: 'Nhập tin nhắn',
//                                   border: InputBorder.none,
//                                   isDense: true,
//                                   contentPadding:
//                                       EdgeInsets.symmetric(vertical: 8),
//                                 ),
//                               ),
//                             ),
//                             const SizedBox(width: 8),
//                             // Nút Mic - Speech to Text
//                             GestureDetector(
//                               onTap: _toggleListening,
//                               child: Padding(
//                                 padding: const EdgeInsets.only(bottom: 8),
//                                 child: Icon(
//                                   _isListening
//                                       ? Icons.mic
//                                       : Icons.mic_none_rounded,
//                                   color: _isListening
//                                       ? Colors.red
//                                       : Colors.black87,
//                                 ),
//                               ),
//                             ),
//                           ],
//                         ),
//                       ),
//                     ),
//                     const SizedBox(width: 12),
//                     // Nút âm thanh bên phải
//                     Container(
//                       padding: const EdgeInsets.all(16),
//                       decoration: BoxDecoration(
//                         color: Colors.grey.withOpacity(0.1),
//                         shape: BoxShape.circle,
//                       ),
//                       child: const Icon(Icons.graphic_eq_rounded,
//                           color: Colors.black87, size: 28),
//                     ),
//                   ],
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   // Widget mô phỏng logo sóng âm đa sắc ở giữa màn hình
//   Widget _buildAILogo() {
//     return Row(
//       mainAxisSize: MainAxisSize.min,
//       crossAxisAlignment: CrossAxisAlignment.center,
//       children: [
//         _waveBar(12, Colors.blueAccent),
//         const SizedBox(width: 6),
//         _waveBar(24, Colors.purpleAccent),
//         const SizedBox(width: 6),
//         _waveBar(35, Colors.orangeAccent),
//         const SizedBox(width: 6),
//         _waveBar(18, Colors.blue.shade300),
//       ],
//     );
//   }

//   Widget _waveBar(double height, Color color) {
//     return Container(
//       width: 8,
//       height: height,
//       decoration: BoxDecoration(
//         color: color,
//         borderRadius: BorderRadius.circular(10),
//       ),
//     );
//   }
// }







import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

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

  // Speech to Text
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _isTyping = false;
  bool _isKeyboardVisible = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();
    
    // Lắng nghe khi keyboard xuất hiện/ẩn
    _focusNode.addListener(() {
      setState(() {
        _isKeyboardVisible = _focusNode.hasFocus;
      });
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
  void _sendMessage() {
    if (_controller.text.trim().isEmpty) return;

    final userMessage = _controller.text.trim();

    setState(() {
      _messages.add({
        'text': userMessage,
        'isUser': true,
        'time': DateTime.now(),
      });
      _isTyping = true;
    });

    _controller.clear();
    _scrollToBottom();

    // Giả lập bot đang trả lời
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() {
          _messages.add({
            'text': _generateBotResponse(userMessage),
            'isUser': false,
            'time': DateTime.now(),
          });
          _isTyping = false;
        });
        _scrollToBottom();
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
    } else if (lowerMessage.contains('cảm ơn') || lowerMessage.contains('thank')) {
      return 'Không có gì! Tôi luôn sẵn sàng giúp đỡ bạn. Còn gì khác tôi có thể hỗ trợ không?';
    } else if (lowerMessage.contains('giờ') || lowerMessage.contains('time')) {
      final now = DateTime.now();
      return 'Bây giờ là ${now.hour}:${now.minute.toString().padLeft(2, '0')}. Chúc bạn có một ngày tuyệt vời!';
    } else if (lowerMessage.contains('bye') || lowerMessage.contains('tạm biệt')) {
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
      }
    });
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
    return Scaffold(
      resizeToAvoidBottomInset: false, // Thêm dòng này để FAB không bị keyboard che
      body: Container(
        width: double.infinity,
        height: double.infinity,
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
        child: SafeArea(
          child: Column(
            children: [
              // Phần tin nhắn
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    // Ẩn keyboard khi tap vào màn hình
                    FocusScope.of(context).unfocus();
                  },
                  child: _messages.isEmpty
                      ? Center(child: _buildAILogo())
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: _messages.length + (_isTyping ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == _messages.length && _isTyping) {
                              return _buildTypingIndicator();
                            }
                            final message = _messages[index];
                            return _buildMessageBubble(
                              message['text'],
                              message['isUser'],
                              message['time'],
                            );
                          },
                        ),
                ),
              ),

              // Thanh nhập liệu phía dưới
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 50),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Ô nhập tin nhắn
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
                            // Nút Mic - Speech to Text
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
                    // Nút gửi tin nhắn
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
        ),
      ),
    );
  }

  // Hiển thị bong bóng tin nhắn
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

  // Hiệu ứng bot đang nhập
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

  // Widget mô phỏng logo sóng âm đa sắc ở giữa màn hình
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