import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_webrtc/flutter_webrtc.dart' hide MessageType;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../crypto/crypto_service.dart';
import '../crypto/key_manager.dart';
import '../models/contact.dart';
import '../models/identity.dart';
import '../models/message.dart';
import '../qr/qr_pairing_service.dart';
import '../webrtc/peer_connection_manager.dart';
import '../webrtc/ice_config.dart';
import 'chat_service.dart';
import 'contact_service.dart';

class SessionService {
  final KeyManager keys;
  final CryptoService crypto;
  final ChatService chat;
  final ContactService contacts;
  final QrPairingService qr;
  final _uuid = const Uuid();

  Identity? self;
  PeerConnectionManager? peer;
  RTCSessionDescription? localDescription;
  String? activeConversationId;
  Contact? activeContact;
  P2PState state = P2PState.idle;

  // Group (mesh) peers keyed by member contact id.
  final Map<String, PeerConnectionManager> groupPeers = {};
  final Map<String, Contact> groupPeerContacts = {};
  final Map<String, String> groupPeerConversations = {};
  final Map<String, RTCSessionDescription> groupLocalDescriptions = {};
  final Set<String> _flushingPending = {};

  final _incoming = StreamController<Message>.broadcast();
  Stream<Message> get incoming => _incoming.stream;

  final _deletions = StreamController<String>.broadcast();
  Stream<String> get deletions => _deletions.stream;

  final _messageUpdates = StreamController<String>.broadcast();
  Stream<String> get messageUpdates => _messageUpdates.stream;

  final _settingsChanged = StreamController<String>.broadcast();
  Stream<String> get settingsChanged => _settingsChanged.stream;

  final Map<String, _FileReceiveBuffer> _fileBuffers = {};

  SessionService({
    required this.keys,
    required this.crypto,
    required this.chat,
    required this.contacts,
    required this.qr,
  });

  Future<void> startPeer({
    required Contact contact,
    required String conversationId,
    required void Function(P2PState) onState,
    required void Function(Map<String, dynamic>) onLocalIce,
  }) async {
    activeContact = contact;
    activeConversationId = conversationId;
    peer = PeerConnectionManager(
      config: const IceConfig(),
      onMessage: _handleWireMessage,
      onStateChange: (s) {
        state = s;
        if (s == P2PState.connectedDirect || s == P2PState.connectedRelay) {
          unawaited(_flushPending('d:$conversationId', peer));
        }
        onState(s);
      },
      onIceCandidate: onLocalIce,
      onLocalDescription: (desc) {
        localDescription = desc;
      },
    );
    await peer!.init();
  }

  Future<void> createOffer() async => peer!.createOffer();

  Future<void> handleRemoteDescription(String sdp, String type) async {
    if (peer == null) return;
    final desc = RTCSessionDescription(sdp, type);
    if (type == 'offer') {
      await peer!.handleOffer(desc);
    } else {
      await peer!.handleAnswer(desc);
    }
  }

  Future<void> addRemoteIce(Map<String, dynamic> candidate) async {
    await peer?.addIceCandidate(candidate);
  }

  Future<String> buildLocalBundle() async {
    await peer?.waitForIceGatheringComplete();
    final desc = localDescription;
    if (desc == null) return '';
    final bundle = {
      'sdp': desc.sdp,
      'type': desc.type,
      'candidates': peer!.localCandidates,
    };
    return base64Encode(utf8.encode(jsonEncode(bundle)));
  }

  Future<void> applyRemoteBundle(String raw) async {
    if (peer == null) return;
    String jsonStr = raw.trim();
    try {
      jsonStr = utf8.decode(base64Decode(jsonStr));
    } catch (_) {}
    final m = jsonDecode(jsonStr) as Map<String, dynamic>;
    final sdp = m['sdp'] as String;
    final type = m['type'] as String;
    await handleRemoteDescription(sdp, type);
    final cands = (m['candidates'] as List<dynamic>?) ?? const [];
    for (final c in cands) {
      await addRemoteIce(Map<String, dynamic>.from(c as Map));
    }
  }

  Future<void> _handleWireMessage(String raw) async {
    try {
      final env = jsonDecode(raw) as Map<String, dynamic>;
      final kind = env['kind'] as String?;

      if (kind == 'file_start') {
        final id = env['id'] as String;
        final convId = env['conv'] as String;
        final buf = _FileReceiveBuffer(
          id: id,
          conversationId: convId,
          senderId: env['from'] as String,
          recipientId: env['to'] as String,
          name: env['name'] as String,
          size: env['size'] as int,
          total: env['total'] as int,
          nonceB64: env['n'] as String,
          macB64: env['m'] as String,
          type: _inferType(env['name'] as String, env['type'] as String?),
          replyToId: env['reply_to'] as String?,
          forwardedFrom: env['forwarded_from'] as String?,
          expireSeconds: (env['expire'] as int?) ?? 0,
        );
        _fileBuffers[id] = buf;
        return;
      }

      if (kind == 'file_chunk') {
        final id = env['id'] as String;
        final buf = _fileBuffers[id];
        if (buf == null) return;
        final idx = env['idx'] as int;
        buf.chunks[idx] = env['data'] as String;
        buf.received++;
        if (buf.received >= buf.total) {
          await _finalizeReceivedFile(buf);
          _fileBuffers.remove(id);
        }
        return;
      }

      if (kind == 'msg_delete') {
        final convId = env['conv'] as String?;
        final msgId = env['id'] as String?;
        if (msgId != null) {
          await chat.deleteMessage(msgId);
          if (convId != null) _deletions.add(convId);
        }
        return;
      }

      if (kind == 'chat_settings') {
        final convId = env['conv'] as String?;
        if (convId == null) return;
        await chat.updateConversationSettings(
          convId,
          restrictSaving: env['restrict_saving'] == 1,
          ttlSeconds: (env['ttl'] as int?) ?? 0,
        );
        _settingsChanged.add(convId);
        return;
      }

      if (kind == 'group_key') {
        await _handleGroupKey(env);
        return;
      }

      final convId = env['conv'] as String;
      final counter = env['counter'] as int;
      final senderId = env['from'] as String;

      if (await chat.isReplay(convId, counter, senderId: senderId)) return;

      final ck = await keys.loadConversationKey(convId);
      if (ck == null || ck.revoked) return;

      final plain = await crypto.aesDecrypt(
        cipherB64: env['c'] as String,
        nonceB64: env['n'] as String,
        macB64: env['m'] as String,
        keyB64: ck.aesKeyBase64,
      );

      Contact? senderContact = activeContact;
      if (senderContact == null || senderContact.id != senderId) {
        try {
          senderContact = await contacts.get(senderId);
        } catch (_) {
          senderContact = null;
        }
      }
      if (env['sig'] != null && senderContact != null) {
        final payload = Uint8List.fromList(
            utf8.encode('$convId|$counter|${env['c']}'));
        final ok = await keys.verify(
          publicKeyB64: senderContact.ed25519PublicKey,
          message: payload,
          signatureB64: env['sig'] as String,
        );
        if (!ok) return;
      }

      final createdAt = DateTime.fromMillisecondsSinceEpoch(env['ts'] as int);
      final payload = _decodeTextPayload(plain);
      final expireSeconds = (payload['expire'] as int?) ?? 0;
      final msgId = env['id'] as String;
      if (payload['edit_of'] != null) {
        await chat.editMessage(
          msgId,
          payload['text'] as String? ?? '',
          createdAt,
        );
        _messageUpdates.add(convId);
        return;
      }
      if (payload['reaction_of'] != null) {
        await chat.setReaction(
          msgId,
          payload['emoji'] as String? ?? '',
          senderId,
          remove: payload['remove'] == true,
        );
        _messageUpdates.add(convId);
        return;
      }
      if (payload['pin_of'] != null) {
        await chat.setMessagePinned(msgId, payload['pinned'] == true);
        _messageUpdates.add(convId);
        return;
      }
      final msg = Message(
        id: env['id'] as String,
        conversationId: convId,
        senderId: senderId,
        recipientId: env['to'] as String,
        type: MessageType.values.firstWhere((e) => e.name == env['type']),
        text: payload['text'] as String? ?? plain,
        createdAt: createdAt,
        status: MessageStatus.delivered,
        nonceCounter: counter,
        signature: env['sig'] as String?,
        replyToId: payload['reply_to'] as String?,
        forwardedFrom: payload['forwarded_from'] as String?,
        expiresAt: expireSeconds > 0
            ? createdAt.add(Duration(seconds: expireSeconds))
            : null,
      );
      await chat.insertMessage(msg);
      _incoming.add(msg);
    } catch (_) {}
  }

  Future<void> _handleGroupKey(Map<String, dynamic> env) async {
    try {
      final convId = env['conv'] as String;
      final senderId = env['from'] as String;
      final sender = await contacts.get(senderId);
      if (sender == null) return;
      final sigPayload = Uint8List.fromList(
          utf8.encode('group_key|$convId|${env['gk']}'));
      final ok = await keys.verify(
        publicKeyB64: sender.ed25519PublicKey,
        message: sigPayload,
        signatureB64: env['sig'] as String,
      );
      if (!ok) return;
      final groupId =
          convId.startsWith('group_') ? convId.substring(6) : convId;
      final wrapKey = await _groupWrapKey(groupId, sender);
      final groupKeyB64 = await crypto.aesDecrypt(
        cipherB64: env['gk'] as String,
        nonceB64: env['n'] as String,
        macB64: env['m'] as String,
        keyB64: wrapKey,
      );
      await keys.storeConversationKey(convId, groupKeyB64);
    } catch (_) {}
  }

  /// Wrap key for a group key: X25519 with the peer, HKDF info 'group_key|<groupId>'.
  Future<String> _groupWrapKey(String groupId, Contact other) async {
    final myPriv = await keys.getIdentityPrivateKey('x25519');
    final shared = await crypto.computeSharedSecret(
      myPrivateKeyB64: myPriv,
      peerPublicKeyB64: other.x25519PublicKey,
    );
    return crypto.deriveConversationKeyB64(
      sharedSecret: shared,
      info: 'group_key|$groupId',
    );
  }

  /// Owner sends the group key to each connected member, encrypted to that member.
  Future<void> distributeGroupKey({
    required String groupId,
    required String conversationId,
    required List<Contact> members,
  }) async {
    if (self == null) return;
    final ck = await keys.loadConversationKey(conversationId);
    if (ck == null) return;
    for (final m in members) {
      final pm = groupPeers[m.id];
      if (pm == null) continue;
      try {
        final wrapKey = await _groupWrapKey(groupId, m);
        final enc = await crypto.aesEncrypt(
          plaintext: ck.aesKeyBase64,
          keyB64: wrapKey,
        );
        final sigPayload = Uint8List.fromList(
            utf8.encode('group_key|$conversationId|${enc.cipherB64}'));
        final sig = await keys.sign(sigPayload);
        pm.sendText(jsonEncode({
          'kind': 'group_key',
          'conv': conversationId,
          'from': self!.id,
          'to': m.id,
          'gk': enc.cipherB64,
          'n': enc.nonceB64,
          'm': enc.macB64,
          'sig': sig,
        }));
      } catch (_) {}
    }
  }

  Future<void> _finalizeReceivedFile(_FileReceiveBuffer buf) async {
    final keysSorted = buf.chunks.keys.toList()..sort();
    final b64 = keysSorted.map((k) => buf.chunks[k]!).join();
    final ck = await keys.loadConversationKey(buf.conversationId);
    if (ck == null || ck.revoked) return;
    final plainBytes = await crypto.aesDecryptBytes(
      cipherB64: b64,
      nonceB64: buf.nonceB64,
      macB64: buf.macB64,
      keyB64: ck.aesKeyBase64,
    );
    final dir = await getApplicationDocumentsDirectory();
    final attachDir = Directory(p.join(dir.path, 'attachments'));
    if (!await attachDir.exists()) await attachDir.create(recursive: true);
    final safeName = buf.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final path = p.join(attachDir.path, '${buf.id}_$safeName');
    await File(path).writeAsBytes(plainBytes);

    final now = DateTime.now();
    final msg = Message(
      id: buf.id,
      conversationId: buf.conversationId,
      senderId: buf.senderId,
      recipientId: buf.recipientId,
      type: buf.type,
      attachmentPath: path,
      attachmentName: buf.name,
      attachmentSize: buf.size,
      createdAt: now,
      status: MessageStatus.delivered,
      nonceCounter: 0,
      replyToId: buf.replyToId,
      forwardedFrom: buf.forwardedFrom,
      expiresAt: buf.expireSeconds > 0
          ? now.add(Duration(seconds: buf.expireSeconds))
          : null,
    );
    await chat.insertMessage(msg);
    _incoming.add(msg);
  }

  Future<Message> sendText({
    required String conversationId,
    required String text,
    String? replyToId,
    String? forwardedFrom,
    int expireSeconds = 0,
  }) async {
    if (self == null || activeContact == null || peer == null) {
      throw StateError('no active session');
    }
    final ck = await keys.loadConversationKey(conversationId);
    if (ck == null) throw StateError('no conversation key');
    final counter = await chat.nextCounter(conversationId, senderId: self!.id);
    final id = _uuid.v4();
    final createdAt = DateTime.now();
    final plainPayload = _encodeTextPayload(
      text,
      replyToId: replyToId,
      forwardedFrom: forwardedFrom,
      expireSeconds: expireSeconds,
    );
    final enc = await crypto.aesEncrypt(
        plaintext: plainPayload, keyB64: ck.aesKeyBase64);
    final sigPayload = Uint8List.fromList(
        utf8.encode('$conversationId|$counter|${enc.cipherB64}'));
    final sig = await keys.sign(sigPayload);
    final env = {
      'v': 1,
      'id': id,
      'conv': conversationId,
      'from': self!.id,
      'to': activeContact!.id,
      'type': MessageType.text.name,
      'ts': createdAt.millisecondsSinceEpoch,
      'counter': counter,
      'c': enc.cipherB64,
      'n': enc.nonceB64,
      'm': enc.macB64,
      'sig': sig,
    };
    peer!.sendText(jsonEncode(env));
    final msg = Message(
      id: id,
      conversationId: conversationId,
      senderId: self!.id,
      recipientId: activeContact!.id,
      type: MessageType.text,
      text: text,
      createdAt: createdAt,
      status: MessageStatus.sent,
      nonceCounter: counter,
      signature: sig,
      replyToId: replyToId,
      forwardedFrom: forwardedFrom,
      expiresAt: expireSeconds > 0
          ? createdAt.add(Duration(seconds: expireSeconds))
          : null,
    );
    await chat.insertMessage(msg);
    return msg;
  }

  Future<Message> sendFile({
    required String conversationId,
    required File file,
    MessageType type = MessageType.file,
    String? replyToId,
    String? forwardedFrom,
    int expireSeconds = 0,
  }) async {
    if (self == null || activeContact == null || peer == null) {
      throw StateError('no active session');
    }
    final ck = await keys.loadConversationKey(conversationId);
    if (ck == null) throw StateError('no conversation key');
    final bytes = await file.readAsBytes();
    final name = p.basename(file.path);
    final enc = await crypto.aesEncryptBytes(
        plaintext: bytes, keyB64: ck.aesKeyBase64);
    const chunkSize = 8192;
    final payload = enc.cipherB64;
    final chunks = <String>[];
    for (var i = 0; i < payload.length; i += chunkSize) {
      final end = (i + chunkSize < payload.length)
          ? i + chunkSize
          : payload.length;
      chunks.add(payload.substring(i, end));
    }
    if (chunks.isEmpty) chunks.add('');
    final id = _uuid.v4();
    final createdAt = DateTime.now();
    final resolvedType = type == MessageType.file
        ? _inferType(name, null)
        : type;
    peer!.sendText(jsonEncode({
      'kind': 'file_start',
      'id': id,
      'conv': conversationId,
      'from': self!.id,
      'to': activeContact!.id,
      'name': name,
      'size': bytes.length,
      'total': chunks.length,
      'n': enc.nonceB64,
      'm': enc.macB64,
      'type': resolvedType.name,
      'reply_to': replyToId,
      'forwarded_from': forwardedFrom,
      'expire': expireSeconds,
    }));
    for (var i = 0; i < chunks.length; i++) {
      peer!.sendText(jsonEncode({
        'kind': 'file_chunk',
        'id': id,
        'idx': i,
        'data': chunks[i],
      }));
    }
    final msg = Message(
      id: id,
      conversationId: conversationId,
      senderId: self!.id,
      recipientId: activeContact!.id,
      type: resolvedType,
      attachmentPath: file.path,
      attachmentName: name,
      attachmentSize: bytes.length,
      createdAt: createdAt,
      status: MessageStatus.sent,
      nonceCounter: 0,
      replyToId: replyToId,
      forwardedFrom: forwardedFrom,
      expiresAt: expireSeconds > 0
          ? createdAt.add(Duration(seconds: expireSeconds))
          : null,
    );
    await chat.insertMessage(msg);
    return msg;
  }

  // ---- Group (mesh) helpers ----

  Future<void> startGroupPeer({
    required Contact contact,
    required String conversationId,
    required void Function(P2PState) onState,
    required void Function(Map<String, dynamic>) onLocalIce,
  }) async {
    groupPeerContacts[contact.id] = contact;
    groupPeerConversations[contact.id] = conversationId;
    final pm = PeerConnectionManager(
      config: const IceConfig(),
      onMessage: _handleWireMessage,
      onStateChange: (s) {
        if (s == P2PState.connectedDirect || s == P2PState.connectedRelay) {
          unawaited(_flushPending('g:${contact.id}', groupPeers[contact.id]));
        }
        onState(s);
      },
      onIceCandidate: onLocalIce,
      onLocalDescription: (desc) {
        groupLocalDescriptions[contact.id] = desc;
      },
    );
    await pm.init();
    groupPeers[contact.id] = pm;
  }

  PeerConnectionManager? groupPeer(String contactId) => groupPeers[contactId];

  Future<void> createGroupOffer(String contactId) async {
    await groupPeers[contactId]?.createOffer();
  }

  Future<void> handleGroupRemoteDescription(
      String contactId, String sdp, String type) async {
    final pm = groupPeers[contactId];
    if (pm == null) return;
    final desc = RTCSessionDescription(sdp, type);
    if (type == 'offer') {
      await pm.handleOffer(desc);
    } else {
      await pm.handleAnswer(desc);
    }
  }

  Future<void> addGroupRemoteIce(
      String contactId, Map<String, dynamic> candidate) async {
    await groupPeers[contactId]?.addIceCandidate(candidate);
  }

  Future<String> buildGroupLocalBundle(String contactId) async {
    final pm = groupPeers[contactId];
    if (pm == null) return '';
    await pm.waitForIceGatheringComplete();
    final desc = groupLocalDescriptions[contactId];
    if (desc == null) return '';
    final bundle = {
      'sdp': desc.sdp,
      'type': desc.type,
      'candidates': pm.localCandidates,
    };
    return base64Encode(utf8.encode(jsonEncode(bundle)));
  }

  Future<void> applyGroupRemoteBundle(
      String contactId, String raw) async {
    final pm = groupPeers[contactId];
    if (pm == null) return;
    String jsonStr = raw.trim();
    try {
      jsonStr = utf8.decode(base64Decode(jsonStr));
    } catch (_) {}
    final m = jsonDecode(jsonStr) as Map<String, dynamic>;
    final sdp = m['sdp'] as String;
    final type = m['type'] as String;
    await handleGroupRemoteDescription(contactId, sdp, type);
    final cands = (m['candidates'] as List<dynamic>?) ?? const [];
    for (final c in cands) {
      await addGroupRemoteIce(contactId, Map<String, dynamic>.from(c as Map));
    }
  }

  Future<Message> sendGroupText({
    required String conversationId,
    required String groupId,
    required String text,
    required List<String> memberContactIds,
    String? replyToId,
    String? forwardedFrom,
    int expireSeconds = 0,
  }) async {
    if (self == null) throw StateError('no identity');
    final ck = await keys.loadConversationKey(conversationId);
    if (ck == null) throw StateError('no group key');
    final counter = await chat.nextCounter(conversationId, senderId: self!.id);
    final id = _uuid.v4();
    final createdAt = DateTime.now();
    final payload = _encodeTextPayload(
      text,
      replyToId: replyToId,
      forwardedFrom: forwardedFrom,
      expireSeconds: expireSeconds,
    );
    final enc =
        await crypto.aesEncrypt(plaintext: payload, keyB64: ck.aesKeyBase64);
    final sigPayload = Uint8List.fromList(
        utf8.encode('$conversationId|$counter|${enc.cipherB64}'));
    final sig = await keys.sign(sigPayload);
    final env = {
      'v': 1,
      'id': id,
      'conv': conversationId,
      'from': self!.id,
      'to': groupId,
      'type': MessageType.text.name,
      'ts': createdAt.millisecondsSinceEpoch,
      'counter': counter,
      'c': enc.cipherB64,
      'n': enc.nonceB64,
      'm': enc.macB64,
      'sig': sig,
    };
    final wire = jsonEncode(env);
    for (final cid in memberContactIds) {
      final pm = groupPeers[cid];
      if (pm != null) {
        try {
          pm.sendText(wire);
        } catch (_) {}
      }
    }
    final msg = Message(
      id: id,
      conversationId: conversationId,
      senderId: self!.id,
      recipientId: groupId,
      type: MessageType.text,
      text: text,
      createdAt: createdAt,
      status: MessageStatus.sent,
      nonceCounter: counter,
      signature: sig,
      replyToId: replyToId,
      forwardedFrom: forwardedFrom,
      expiresAt: expireSeconds > 0
          ? createdAt.add(Duration(seconds: expireSeconds))
          : null,
    );
    await chat.insertMessage(msg);
    return msg;
  }

  Future<Message> sendGroupFile({
    required String conversationId,
    required String groupId,
    required File file,
    required List<String> memberContactIds,
    MessageType type = MessageType.file,
    String? replyToId,
    String? forwardedFrom,
    int expireSeconds = 0,
  }) async {
    if (self == null) throw StateError('no identity');
    final ck = await keys.loadConversationKey(conversationId);
    if (ck == null) throw StateError('no group key');
    final bytes = await file.readAsBytes();
    final name = p.basename(file.path);
    final enc = await crypto.aesEncryptBytes(
        plaintext: bytes, keyB64: ck.aesKeyBase64);
    const chunkSize = 8192;
    final payload = enc.cipherB64;
    final chunks = <String>[];
    for (var i = 0; i < payload.length; i += chunkSize) {
      final end = (i + chunkSize < payload.length)
          ? i + chunkSize
          : payload.length;
      chunks.add(payload.substring(i, end));
    }
    if (chunks.isEmpty) chunks.add('');
    final id = _uuid.v4();
    final createdAt = DateTime.now();
    final resolvedType = type == MessageType.file
        ? _inferType(name, null)
        : type;
    final startEnv = jsonEncode({
      'kind': 'file_start',
      'id': id,
      'conv': conversationId,
      'from': self!.id,
      'to': groupId,
      'name': name,
      'size': bytes.length,
      'total': chunks.length,
      'n': enc.nonceB64,
      'm': enc.macB64,
      'type': resolvedType.name,
      'reply_to': replyToId,
      'forwarded_from': forwardedFrom,
      'expire': expireSeconds,
    });
    for (final cid in memberContactIds) {
      final pm = groupPeers[cid];
      if (pm != null) {
        try {
          pm.sendText(startEnv);
          for (var i = 0; i < chunks.length; i++) {
            pm.sendText(jsonEncode({
              'kind': 'file_chunk',
              'id': id,
              'idx': i,
              'data': chunks[i],
            }));
          }
        } catch (_) {}
      }
    }
    final msg = Message(
      id: id,
      conversationId: conversationId,
      senderId: self!.id,
      recipientId: groupId,
      type: resolvedType,
      attachmentPath: file.path,
      attachmentName: name,
      attachmentSize: bytes.length,
      createdAt: createdAt,
      status: MessageStatus.sent,
      nonceCounter: 0,
      replyToId: replyToId,
      forwardedFrom: forwardedFrom,
      expiresAt: expireSeconds > 0
          ? createdAt.add(Duration(seconds: expireSeconds))
          : null,
    );
    await chat.insertMessage(msg);
    return msg;
  }

  /// Sends an encrypted edit of an existing text message.
  Future<void> sendEditText({
    required String conversationId,
    required String messageId,
    required String text,
  }) async {
    if (self == null) return;
    await _sendEncryptedUpdate(
      conversationId: conversationId,
      messageId: messageId,
      fields: {'edit_of': messageId, 'text': text},
    );
    await chat.editMessage(messageId, text, DateTime.now());
  }

  /// Sends an encrypted reaction add/remove for a message.
  Future<void> sendReaction({
    required String conversationId,
    required String messageId,
    required String emoji,
    bool remove = false,
  }) async {
    if (self == null) return;
    await _sendEncryptedUpdate(
      conversationId: conversationId,
      messageId: messageId,
      fields: {'reaction_of': messageId, 'emoji': emoji, 'remove': remove},
    );
    await chat.setReaction(messageId, emoji, self!.id, remove: remove);
  }

  /// Sends an encrypted pin/unpin request for a message.
  Future<void> sendPinMessage({
    required String conversationId,
    required String messageId,
    required bool pinned,
  }) async {
    if (self == null) return;
    await _sendEncryptedUpdate(
      conversationId: conversationId,
      messageId: messageId,
      fields: {'pin_of': messageId, 'pinned': pinned},
    );
    await chat.setMessagePinned(messageId, pinned);
  }

  Future<void> _sendEncryptedUpdate({
    required String conversationId,
    required String messageId,
    required Map<String, dynamic> fields,
  }) async {
    final msg = await chat.messageById(messageId);
    if (msg == null) return;
    final ck = await keys.loadConversationKey(conversationId);
    if (ck == null || ck.revoked) return;
    final counter = DateTime.now().microsecondsSinceEpoch;
    final payload = jsonEncode({'_sc': 1, ...fields});
    final enc = await crypto.aesEncrypt(
      plaintext: payload,
      keyB64: ck.aesKeyBase64,
    );
    final sigPayload = Uint8List.fromList(
        utf8.encode('$conversationId|$counter|${enc.cipherB64}'));
    final sig = await keys.sign(sigPayload);
    final env = {
      'v': 1,
      'id': messageId,
      'conv': conversationId,
      'from': self!.id,
      'to': msg.recipientId,
      'type': MessageType.text.name,
      'ts': DateTime.now().millisecondsSinceEpoch,
      'counter': counter,
      'c': enc.cipherB64,
      'n': enc.nonceB64,
      'm': enc.macB64,
      'sig': sig,
    };
    _broadcast(conversationId, jsonEncode(env));
  }

  /// Sends a delete request to all connected peers of the conversation.
  Future<void> deleteMessageEverywhere(
      String conversationId, String messageId) async {
    if (self == null) return;
    final wire = jsonEncode({
      'kind': 'msg_delete',
      'conv': conversationId,
      'id': messageId,
      'from': self!.id,
    });
    _broadcast(conversationId, wire);
  }

  /// Sends chat settings (restrict saving, auto-delete timer) to peers.
  Future<void> sendChatSettings({
    required String conversationId,
    required bool restrictSaving,
    required int ttlSeconds,
  }) async {
    if (self == null) return;
    final wire = jsonEncode({
      'kind': 'chat_settings',
      'conv': conversationId,
      'from': self!.id,
      'restrict_saving': restrictSaving ? 1 : 0,
      'ttl': ttlSeconds,
    });
    _broadcast(conversationId, wire);
  }

  void _broadcast(String conversationId, String wire) {
    if (!conversationId.startsWith('group_')) {
      final target = 'd:$conversationId';
      final pm = activeConversationId == conversationId ? peer : null;
      if (pm != null && pm.isOpen) {
        try {
          pm.sendText(wire);
        } catch (_) {}
      } else {
        unawaited(chat.queuePendingUpdate(target, wire));
      }
    }
    for (final entry in groupPeers.entries) {
      if (groupPeerConversations[entry.key] != conversationId) continue;
      if (entry.value.isOpen) {
        try {
          entry.value.sendText(wire);
        } catch (_) {}
      } else {
        unawaited(chat.queuePendingUpdate('g:${entry.key}', wire));
      }
    }
  }

  /// Re-sends locally queued frames after a peer reconnects, then removes them.
  Future<void> _flushPending(String target, PeerConnectionManager? pm) async {
    if (pm == null || !pm.isOpen) return;
    if (!_flushingPending.add(target)) return;
    try {
      final rows = await chat.pendingUpdatesFor(target);
      for (final row in rows) {
        if (!pm.isOpen) break;
        final wire = row['wire'] as String?;
        final id = row['id'] as int?;
        if (wire == null || id == null) continue;
        try {
          pm.sendText(wire);
          await chat.deletePendingUpdate(id);
        } catch (_) {}
      }
    } finally {
      _flushingPending.remove(target);
    }
  }

  String _encodeTextPayload(
    String text, {
    String? replyToId,
    String? forwardedFrom,
    int expireSeconds = 0,
  }) {
    if (replyToId == null && forwardedFrom == null && expireSeconds == 0) {
      return text;
    }
    return jsonEncode({
      '_sc': 1,
      'text': text,
      if (replyToId != null) 'reply_to': replyToId,
      if (forwardedFrom != null) 'forwarded_from': forwardedFrom,
      if (expireSeconds > 0) 'expire': expireSeconds,
    });
  }

  Map<String, dynamic> _decodeTextPayload(String plain) {
    try {
      final decoded = jsonDecode(plain);
      if (decoded is Map<String, dynamic> && decoded['_sc'] == 1) {
        return decoded;
      }
    } catch (_) {}
    return {'text': plain};
  }

  MessageType _inferType(String name, String? hint) {
    if (hint != null) {
      for (final t in MessageType.values) {
        if (t.name == hint) return t;
      }
    }
    final ext = p.extension(name).toLowerCase();
    if (ext == '.jpg' ||
        ext == '.jpeg' ||
        ext == '.png' ||
        ext == '.gif' ||
        ext == '.webp' ||
        ext == '.bmp' ||
        ext == '.heic') {
      return MessageType.image;
    }
    if (ext == '.mp4' ||
        ext == '.mov' ||
        ext == '.mkv' ||
        ext == '.avi' ||
        ext == '.webm' ||
        ext == '.3gp' ||
        ext == '.m4v') {
      return MessageType.video;
    }
    if (ext == '.mp3' ||
        ext == '.m4a' ||
        ext == '.aac' ||
        ext == '.ogg' ||
        ext == '.opus' ||
        ext == '.wav' ||
        ext == '.flac') {
      return MessageType.voice;
    }
    return MessageType.file;
  }

  Future<void> disposeGroupPeer(String contactId) async {
    try {
      await groupPeers[contactId]?.close();
    } catch (_) {}
    groupPeers.remove(contactId);
    groupPeerContacts.remove(contactId);
    groupPeerConversations.remove(contactId);
    groupLocalDescriptions.remove(contactId);
  }

}
class _FileReceiveBuffer {
  final String id;
  final String conversationId;
  final String senderId;
  final String recipientId;
  final String name;
  final int size;
  final int total;
  final String nonceB64;
  final String macB64;
  final MessageType type;
  final String? replyToId;
  final String? forwardedFrom;
  final int expireSeconds;
  final Map<int, String> chunks = {};
  int received = 0;

  _FileReceiveBuffer({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.recipientId,
    required this.name,
    required this.size,
    required this.total,
    required this.nonceB64,
    required this.macB64,
    this.type = MessageType.file,
    this.replyToId,
    this.forwardedFrom,
    this.expireSeconds = 0,
  });
}
