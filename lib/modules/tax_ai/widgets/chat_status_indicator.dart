import 'package:flutter/material.dart';
import 'package:ezbiz/modules/tax_ai/models/chat_state.dart';

class ChatStatusIndicator extends StatelessWidget {
  final ChatState currentState;
  final String hintText;

  const ChatStatusIndicator({
    super.key,
    required this.currentState,
    required this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    if (currentState != ChatState.thinking) return const SizedBox.shrink();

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
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text(
              hintText,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

