import 'package:flutter/material.dart';
import 'package:ezbiz/modules/tax_ai/controllers/tax_ai_controller.dart';
import 'package:ezbiz/modules/tax_ai/models/chat_state.dart';
import 'package:ezbiz/modules/tax_ai/widgets/chat_empty_state.dart';
import 'package:ezbiz/modules/tax_ai/widgets/chat_history_drawer.dart';
import 'package:ezbiz/modules/tax_ai/widgets/chat_input_area.dart';
import 'package:ezbiz/modules/tax_ai/widgets/chat_message_bubble.dart';
import 'package:ezbiz/modules/tax_ai/widgets/chat_status_indicator.dart';

class ChatAiPage extends StatefulWidget {
  const ChatAiPage({super.key});

  @override
  State<ChatAiPage> createState() => _ChatAiPageState();
}

class _ChatAiPageState extends State<ChatAiPage>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  late final TaxAiController _controller;

  // Animation cho overlay lịch sử chat
  late AnimationController _historyAnimController;
  late Animation<Offset> _historySlideAnimation;
  late Animation<double> _historyFadeAnimation;
  bool _showHistory = false;

  @override
  void initState() {
    super.initState();
    _controller = TaxAiController();
    _controller.init();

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
  }

  void _openHistory() {
    setState(() => _showHistory = true);
    _historyAnimController.forward();
  }

  void _closeHistory() {
    _historyAnimController.reverse().then((_) {
      if (mounted) setState(() => _showHistory = false);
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

  Widget _buildMessageList() {
    if (_controller.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_controller.messages.isEmpty) {
      return const ChatEmptyState();
    }

    final double statusHeight =
        (_controller.currentState == ChatState.thinking) ? 46.0 : 30.0;

    return ListView.builder(
      controller: _controller.scrollController,
      cacheExtent: 3500.0,
      addAutomaticKeepAlives: true,
      addRepaintBoundaries: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        top: 0,
        left: 16,
        right: 16,
        bottom: 16 + statusHeight,
      ),
      itemCount: _controller.messages.length,
      itemBuilder: (context, index) => ChatMessageBubble(
        key: ValueKey('${_controller.messages[index]['time']}_$index'),
        message: _controller.messages[index],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, child) {
        final isProcessing = _controller.currentState == ChatState.thinking ||
            _controller.currentState == ChatState.streaming;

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
                              onTap: _controller.createNewSession,
                              isPrimary: true,
                              tooltip: "Bắt đầu cuộc trò chuyện mới",
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Message List
                  Expanded(
                    child: _buildMessageList(),
                  ),

                  // Status Indicator
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    child: ChatStatusIndicator(
                      currentState: _controller.currentState,
                      hintText: _controller.processingHints[
                          _controller.hintIndex.clamp(
                              0, _controller.processingHints.length - 1)],
                    ),
                  ),

                  // Input Area
                  ChatInputArea(
                    controller: _controller.textController,
                    focusNode: _controller.focusNode,
                    isProcessing: isProcessing,
                    isListening: _controller.isListening,
                    onToggleListening: _controller.toggleListening,
                    onSend: _controller.sendMessage,
                    onCancel: _controller.cancelRequest,
                  ),
                ],
              ),

              // Sidebar Overlay Lịch sử
              if (_showHistory)
                ChatHistoryDrawer(
                  fadeAnimation: _historyFadeAnimation,
                  slideAnimation: _historySlideAnimation,
                  sessions: _controller.sessionHistory,
                  currentSessionId: _controller.currentSessionId,
                  onClose: _closeHistory,
                  onSelectSession: (sessionId) {
                    _closeHistory();
                    _controller.selectSession(sessionId);
                  },
                  onDeleteSession: _controller.deleteSession,
                ),

              // Nút nhảy xuống cuối danh sách
              if (_controller.showScrollToBottom)
                Positioned(
                  bottom: MediaQuery.of(context).padding.bottom + 110,
                  right: 16,
                  child: FloatingActionButton.small(
                    elevation: 2,
                    backgroundColor: Colors.white,
                    onPressed: _controller.jumpToBottom,
                    child: const Icon(
                      Icons.keyboard_arrow_down,
                      color: Colors.blueAccent,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _historyAnimController.dispose();
    _controller.dispose();
    super.dispose();
  }
}
