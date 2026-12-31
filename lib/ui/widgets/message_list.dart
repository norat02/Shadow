import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/message.dart';
import '../../theme.dart';
import 'message_bubble.dart';

/// Telegram-style message list: day separators, grouped consecutive bubbles,
/// and a scroll-to-bottom button.
class MessageListView extends StatefulWidget {
  const MessageListView({
    super.key,
    required this.messages,
    required this.selfId,
    required this.findMessage,
    this.onLongPress,
  });

  final List<Message> messages;
  final String? selfId;
  final Message? Function(String? id) findMessage;
  final void Function(Message m)? onLongPress;

  @override
  State<MessageListView> createState() => _MessageListViewState();
}

class _MessageListViewState extends State<MessageListView> {
  final _scroll = ScrollController();
  bool _showJump = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBottom(false));
  }

  @override
  void didUpdateWidget(covariant MessageListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.messages.length > oldWidget.messages.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBottom(true));
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  bool get _nearBottom {
    if (!_scroll.hasClients) return true;
    final pos = _scroll.position;
    return pos.maxScrollExtent - pos.pixels < 120;
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final shouldShow = !_nearBottom;
    if (shouldShow != _showJump) {
      setState(() => _showJump = shouldShow);
    }
  }

  void _jumpToBottom(bool animate) {
    if (!mounted || !_scroll.hasClients) return;
    final target = _scroll.position.maxScrollExtent;
    if (animate) {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    } else {
      _scroll.jumpTo(target);
    }
    if (_showJump) setState(() => _showJump = false);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _grouped(Message a, Message b) =>
      a.senderId == b.senderId &&
      _sameDay(a.createdAt, b.createdAt) &&
      b.createdAt.difference(a.createdAt).inMinutes.abs() <= 5;

  String _dayLabel(BuildContext context, DateTime dt) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    if (_sameDay(dt, now)) return l10n.today;
    final yesterday = now.subtract(const Duration(days: 1));
    if (_sameDay(dt, yesterday)) return l10n.yesterday;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final entries = <_Entry>[];
    final msgs = widget.messages;
    for (var i = 0; i < msgs.length; i++) {
      final m = msgs[i];
      final prev = i > 0 ? msgs[i - 1] : null;
      final next = i + 1 < msgs.length ? msgs[i + 1] : null;
      if (prev == null || !_sameDay(prev.createdAt, m.createdAt)) {
        entries.add(_Entry.divider(m.createdAt));
      }
      entries.add(_Entry.message(
        m,
        groupedTop: prev != null && _grouped(prev, m),
        groupedBottom: next != null && _grouped(m, next),
      ));
    }

    return Stack(
      children: [
        ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: entries.length,
          itemBuilder: (ctx, i) {
            final e = entries[i];
            if (e.day != null) {
              return Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _dayLabel(context, e.day!),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            }
            final m = e.message!;
            final isMe = m.senderId == widget.selfId;
            return MessageBubble(
              message: m,
              isMe: isMe,
              replyTo: widget.findMessage(m.replyToId),
              groupedTop: e.groupedTop,
              groupedBottom: e.groupedBottom,
              onLongPress: widget.onLongPress == null
                  ? null
                  : () => widget.onLongPress!(m),
            );
          },
        ),
        Positioned(
          right: 12,
          bottom: 12,
          child: AnimatedScale(
            scale: _showJump ? 1 : 0,
            duration: const Duration(milliseconds: 150),
            child: Material(
              color: ShadowTheme.surfaceOf(context),
              shape: const CircleBorder(),
              elevation: 3,
              child: IconButton(
                icon: const Icon(Icons.keyboard_arrow_down),
                color: ShadowTheme.mutedOf(context),
                onPressed: () => _jumpToBottom(true),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Entry {
  _Entry.divider(this.day)
      : message = null,
        groupedTop = false,
        groupedBottom = false;
  _Entry.message(
    this.message, {
    required this.groupedTop,
    required this.groupedBottom,
  }) : day = null;

  final DateTime? day;
  final Message? message;
  final bool groupedTop;
  final bool groupedBottom;
}
