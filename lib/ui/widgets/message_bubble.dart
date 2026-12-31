import 'dart:io';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/message.dart';
import '../../theme.dart';

/// Auto-delete timer options shared by chat screens.
const messageTtlOptions = <int, String>{
  0: 'Tắt',
  10: '10 giây',
  60: '1 phút',
  3600: '1 giờ',
  86400: '1 ngày',
  604800: '1 tuần',
};

String messageTtlLabel(int seconds) =>
    messageTtlOptions[seconds] ?? 'Tắt';

/// Short preview text for reply quotes and lists.
String messagePreview(Message m) {
  switch (m.type) {
    case MessageType.image:
      return 'Ảnh';
    case MessageType.video:
      return 'Video';
    case MessageType.voice:
      return 'Tin nhắn thoại';
    case MessageType.file:
      return m.attachmentName ?? 'Tệp';
    case MessageType.text:
      return m.text ?? '';
  }
}

/// Telegram-style message bubble with reply, forward, media and timer info.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.replyTo,
    this.showStatus = true,
    this.onLongPress,
    this.groupedTop = false,
    this.groupedBottom = false,
  });

  final Message message;
  final bool isMe;
  final Message? replyTo;
  final bool showStatus;
  final VoidCallback? onLongPress;
  final bool groupedTop;
  final bool groupedBottom;

  @override
  Widget build(BuildContext context) {
    final textColor = ShadowTheme.bubbleTextOf(context);
    final timeColor = ShadowTheme.bubbleTimeOf(context);
    final radius = BorderRadius.only(
      topLeft: Radius.circular(isMe ? 16 : (groupedTop ? 4 : 16)),
      topRight: Radius.circular(isMe ? (groupedTop ? 4 : 16) : 16),
      bottomLeft: Radius.circular(isMe ? 16 : (groupedBottom ? 16 : 4)),
      bottomRight: Radius.circular(isMe ? (groupedBottom ? 16 : 4) : 16),
    );
    final screenW = MediaQuery.of(context).size.width * 0.82;
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: screenW > 520 ? 520 : screenW,
        ),
        child: GestureDetector(
          onLongPress: onLongPress,
          child: Container(
            margin: EdgeInsets.symmetric(
                horizontal: 10, vertical: groupedTop ? 1 : 3),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            decoration: BoxDecoration(
              color: isMe
                  ? ShadowTheme.bubbleOutOf(context)
                  : ShadowTheme.bubbleInOf(context),
              borderRadius: radius,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.forwardedFrom != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.shortcut, size: 13, color: timeColor),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Chuyển tiếp từ ${message.forwardedFrom}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: timeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (message.replyToId != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border(
                        left: BorderSide(
                          color: ShadowTheme.isDark(context)
                              ? ShadowTheme.neon
                              : ShadowTheme.purple,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trả lời',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: ShadowTheme.isDark(context)
                                ? ShadowTheme.neon
                                : ShadowTheme.purple,
                          ),
                        ),
                        Text(
                          replyTo == null
                              ? 'Tin nhắn gốc không còn'
                              : messagePreview(replyTo!),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: textColor),
                        ),
                      ],
                    ),
                  ),
                _content(context, textColor),
                if (message.reactions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: message.reactions.entries.map((e) {
                        final count = e.value.length;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            count > 1 ? '${e.key} $count' : e.key,
                            style: TextStyle(fontSize: 12, color: textColor),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                const SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (message.isPinned) ...[
                      Icon(Icons.push_pin, size: 12, color: timeColor),
                      const SizedBox(width: 3),
                    ],
                    if (message.expiresAt != null) ...[
                      Icon(Icons.timer_outlined, size: 12, color: timeColor),
                      const SizedBox(width: 2),
                    ],
                    Text(
                      _time(message.createdAt),
                      style: TextStyle(color: timeColor, fontSize: 11),
                    ),
                    if (message.editedAt != null)
                      Text(
                        ' ${AppLocalizations.of(context).edited}',
                        style: TextStyle(color: timeColor, fontSize: 11),
                      ),
                    if (showStatus && isMe) ...[
                      const SizedBox(width: 4),
                      Icon(
                        message.status == MessageStatus.read
                            ? Icons.done_all
                            : message.status == MessageStatus.failed
                                ? Icons.error_outline
                                : Icons.done,
                        size: 14,
                        color: message.status == MessageStatus.read
                            ? (ShadowTheme.isDark(context)
                                ? ShadowTheme.neon
                                : ShadowTheme.purple)
                            : timeColor,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Color textColor) {
    final name = message.attachmentName ?? 'file';
    final size = message.attachmentSize == null
        ? ''
        : ' (${_size(message.attachmentSize!)})';
    if (message.type == MessageType.image &&
        message.attachmentPath != null &&
        File(message.attachmentPath!).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(message.attachmentPath!),
          height: 200,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _row(
            Icons.broken_image_outlined,
            '$name$size',
            context,
          ),
        ),
      );
    }
    if (message.type == MessageType.image) {
      return _row(Icons.image_outlined, '$name$size', context);
    }
    if (message.type == MessageType.video) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 110,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.35),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.play_circle_fill,
                color: Colors.white, size: 40),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '$name$size',
              style: TextStyle(color: textColor, fontSize: 14),
            ),
          ),
        ],
      );
    }
    if (message.type == MessageType.voice) {
      return _row(Icons.mic_none, '$name$size', context);
    }
    if (message.type == MessageType.file) {
      return _row(Icons.insert_drive_file_outlined, '$name$size', context);
    }
    return Text(
      message.text ?? '',
      style: TextStyle(color: textColor, fontSize: 15, height: 1.3),
    );
  }

  Widget _row(IconData icon, String text, BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: ShadowTheme.bubbleTimeOf(context), size: 22),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              color: ShadowTheme.bubbleTextOf(context),
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  static String _time(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}';
  }

  static String _size(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '$bytes B';
  }
}
