import 'dart:convert';
import 'dart:typed_data';

import '../crypto/crypto_service.dart';
import '../models/message.dart';
import 'chat_service.dart';

/// Signature verification for incoming P2P frames.
///
/// New frames sign `kind|id|conv|from|to|counter|ciphertext`.
/// Legacy frames (queued before the upgrade) still verify with the old
/// payload so pending_updates entries keep working.
class FrameVerifier {
  final CryptoService crypto;
  const FrameVerifier(this.crypto);

  /// Version marker for the extended signature format.
  static const int sigVersion = 2;

  static String signaturePayload({
    required String kind,
    required String id,
    required String conv,
    required String from,
    required String to,
    required int counter,
    String? ciphertext,
  }) =>
      '$kind|$id|$conv|$from|$to|$counter|${ciphertext ?? ''}';

  static String legacyTextPayload({
    required String conv,
    required int counter,
    required String ciphertext,
  }) =>
      '$conv|$counter|$ciphertext';

  static String legacyGroupKeyPayload({
    required String conv,
    required String gk,
  }) =>
      'group_key|$conv|$gk';

  /// Verifies `sig` on [env] with [publicKeyB64]. Missing fields or a
  /// mismatching signature return false.
  Future<bool> verify({
    required Map<String, dynamic> env,
    required String publicKeyB64,
    required String kind,
  }) async {
    final sig = env['sig'];
    if (sig is! String || sig.isEmpty) return false;
    final from = env['from'];
    final conv = env['conv'];
    if (from is! String || conv is! String) return false;
    String payload;
    if (env['sigv'] == sigVersion) {
      final id = env['id'];
      final to = env['to'];
      final counter = env['counter'];
      if (id is! String || to is! String || counter is! int) return false;
      payload = signaturePayload(
        kind: kind,
        id: id,
        conv: conv,
        from: from,
        to: to,
        counter: counter,
        ciphertext: env['c'] is String ? env['c'] as String : null,
      );
    } else if (kind == 'group_key') {
      final gk = env['gk'];
      if (gk is! String) return false;
      payload = legacyGroupKeyPayload(conv: conv, gk: gk);
    } else {
      final counter = env['counter'];
      final cipher = env['c'];
      if (counter is! int || cipher is! String) return false;
      payload = legacyTextPayload(
        conv: conv,
        counter: counter,
        ciphertext: cipher,
      );
    }
    return crypto.ed25519Verify(
      publicKeyB64: publicKeyB64,
      message: Uint8List.fromList(utf8.encode(payload)),
      signatureB64: sig,
    );
  }
}

/// Permission rules for incoming frames.
class FramePolicy {
  static bool isGroupConversation(String convId) =>
      convId.startsWith('group_');

  /// The frame's `from` must match the contact behind the data channel.
  static String? senderForPeer(Map<String, dynamic> env, String peerId) {
    final from = env['from'];
    if (from is! String || from != peerId) return null;
    return from;
  }

  /// Direct chat belongs to the sender contact. Group chat requires the
  /// group to exist and the sender to be its owner or a listed member.
  static bool isMember({
    required String convId,
    required String senderId,
    required String? directContactId,
    required String? groupOwnerId,
    required List<String> groupMemberIds,
  }) {
    if (isGroupConversation(convId)) {
      if (groupOwnerId == null) return false;
      return senderId == groupOwnerId || groupMemberIds.contains(senderId);
    }
    return directContactId == senderId;
  }

  static bool canEdit({
    required String senderId,
    required Message? target,
    required String convId,
  }) {
    if (target == null) return false;
    return target.senderId == senderId && target.conversationId == convId;
  }

  /// Author may delete own message. Group owner may delete any message in
  /// the group. Target must belong to [convId].
  static bool canDelete({
    required String senderId,
    required Message? target,
    required String convId,
    required bool isGroup,
    required String? groupOwnerId,
  }) {
    if (target == null || target.conversationId != convId) return false;
    if (target.senderId == senderId) return true;
    return isGroup && groupOwnerId != null && senderId == groupOwnerId;
  }

  /// Reaction and pin are allowed for any conversation member as long as
  /// the target message belongs to the conversation.
  static bool canReactOrPin({
    required Message? target,
    required String convId,
  }) =>
      target != null && target.conversationId == convId;

  /// Settings: any member of a direct chat. In a group the owner can always
  /// change settings; members can change them unless the owner locked it.
  static bool canChangeSettings({
    required String senderId,
    required bool isGroup,
    required String? groupOwnerId,
    required bool settingsLocked,
    required bool isMember,
  }) {
    if (!isMember) return false;
    if (!isGroup) return true;
    if (senderId == groupOwnerId) return true;
    return !settingsLocked;
  }
}

/// Sends locally queued frames to a peer that is open again, deleting each
/// row after it was handed to the data channel.
Future<void> flushPendingUpdates({
  required String target,
  required bool Function() isOpen,
  required void Function(String wire) send,
  required ChatService chat,
  required Set<String> flushing,
}) async {
  if (!isOpen()) return;
  if (!flushing.add(target)) return;
  try {
    final rows = await chat.pendingUpdatesFor(target);
    for (final row in rows) {
      if (!isOpen()) break;
      final wire = row['wire'] as String?;
      final id = row['id'] as int?;
      if (wire == null || id == null) continue;
      try {
        send(wire);
        await chat.deletePendingUpdate(id);
      } catch (_) {}
    }
  } finally {
    flushing.remove(target);
  }
}
