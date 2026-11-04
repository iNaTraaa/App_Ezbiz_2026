import 'package:flutter/material.dart';

class ChatHistoryDrawer extends StatelessWidget {
  final Animation<double> fadeAnimation;
  final Animation<Offset> slideAnimation;
  final List<Map<String, dynamic>> sessions;
  final String currentSessionId;
  final VoidCallback onClose;
  final Function(String sessionId) onSelectSession;
  final Function(String sessionId) onDeleteSession;

  const ChatHistoryDrawer({
    super.key,
    required this.fadeAnimation,
    required this.slideAnimation,
    required this.sessions,
    required this.currentSessionId,
    required this.onClose,
    required this.onSelectSession,
    required this.onDeleteSession,
  });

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

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onClose,
      child: FadeTransition(
        opacity: fadeAnimation,
        child: Container(
          color: Colors.black.withOpacity(0.4),
          child: Row(
            children: [
              SlideTransition(
                position: slideAnimation,
                child: GestureDetector(
                  onTap: () {}, // Chặn tap lan truyền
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
                        // Header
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
                                  onTap: onClose,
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
                        // List
                        Expanded(
                          child: sessions.isEmpty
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
                                  itemCount: sessions.length,
                                  itemBuilder: (context, index) {
                                    final s = sessions[index];
                                    final isSelected =
                                        currentSessionId == s['id'];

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
                                        onDeleteSession(s['id']);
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
                                                  : Colors.black87,
                                            ),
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
                                          onTap: () {
                                            onSelectSession(s['id']);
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
}

