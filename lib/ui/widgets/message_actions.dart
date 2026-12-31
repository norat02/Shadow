import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/message.dart';

const chatReactionEmojis = [
  '👍',
  '❤️',
  '😂',
  '😮',
  '😢',
  '🔥',
  '🎉',
  '🙏',
];

/// Emoji the given user has already placed on [m], if any.
String? currentUserReaction(Message m, String? selfId) {
  if (selfId == null) return null;
  for (final e in m.reactions.entries) {
    if (e.value.contains(selfId)) return e.key;
  }
  return null;
}

Future<String?> showEditMessageDialog(BuildContext context, Message m) async {
  final ctrl = TextEditingController(text: m.text ?? '');
  final l10n = AppLocalizations.of(context);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.editMessage),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        minLines: 1,
        maxLines: 5,
        decoration: InputDecoration(hintText: l10n.editHint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.close),
        ),
        ElevatedButton(
          onPressed: () {
            final text = ctrl.text.trim();
            if (text.isEmpty) return;
            Navigator.pop(ctx, text);
          },
          child: Text(l10n.save),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

/// Shows reaction choices. [onPick] gets the emoji and whether to remove it.
Future<void> showReactionPicker(
  BuildContext context,
  Message m,
  String? selfId,
  void Function(String emoji, bool remove) onPick,
) async {
  final current = currentUserReaction(m, selfId);
  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: chatReactionEmojis.map((e) {
            final selected = e == current;
            return InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () {
                Navigator.pop(ctx);
                onPick(e, selected);
              },
              child: Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? Theme.of(ctx).colorScheme.primary.withOpacity(0.2)
                      : null,
                ),
                child: Text(e, style: const TextStyle(fontSize: 26)),
              ),
            );
          }).toList(),
        ),
      ),
    ),
  );
}
