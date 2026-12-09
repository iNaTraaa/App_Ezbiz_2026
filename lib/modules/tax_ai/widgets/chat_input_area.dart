import 'package:flutter/material.dart';

class ChatInputArea extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isProcessing;
  final bool isListening;
  final VoidCallback onToggleListening;
  final VoidCallback onSend;
  final VoidCallback onCancel;

  const ChatInputArea({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isProcessing,
    required this.isListening,
    required this.onToggleListening,
    required this.onSend,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 45,
      ),
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 255, 255, 255),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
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
                      controller: controller,
                      focusNode: focusNode,
                      maxLines: 5,
                      minLines: 1,
                      enabled: !isProcessing,
                      decoration: const InputDecoration(
                        hintText: "Nhập tin nhắn...",
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.mic_none,
                      color: isListening
                          ? Colors.blueAccent
                          : Colors.grey.shade600,
                    ),
                    onPressed: isProcessing ? null : onToggleListening,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: isProcessing ? onCancel : onSend,
            child: CircleAvatar(
              radius: 22,
              backgroundColor:
                  isProcessing ? Colors.red.shade400 : Colors.blueAccent,
              child: isProcessing
                  ? const Icon(Icons.stop_rounded,
                      color: Colors.white, size: 24)
                  : const Icon(Icons.send, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

