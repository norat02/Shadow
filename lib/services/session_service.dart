import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../crypto/crypto_service.dart';
import '../crypto/key_manager.dart';
import '../models/contact.dart';
import '../models/identity.dart';
import '../models/message.dart';
import '../qr/qr_pairing_service.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' hide MessageType;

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

  final _incoming = StreamController<Message>.broadcast();
  Stream<Message> get incoming => _incoming.stream;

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
    localDescription = peer != null ? localDescription : null;
  }

  Future<void> addRemoteIce(Map<String, dynamic> candidate) async {
    await peer?.addIceCandidate(candidate);
  }

  Future<void> _handleWireMessage(String raw) async {
    try {
      final env = jsonDecode(raw) as Map<String, dynamic>;
      final convId = env['conv'] as String;
      final counter = env['counter'] as int;
      final senderId = env['from'] as String;

      if (await chat.isReplay(convId, counter)) return;

      final ck = await keys.loadConversationKey(convId);
      if (ck == null || ck.revoked) return;

      final plain = await crypto.aesDecrypt(
        cipherB64: env['c'] as String,
        nonceB64: env['n'] as String,
        macB64: env['m'] as String,
        keyB64: ck.aesKeyBase64,
      );

      if (env['sig'] != null && activeContact != null) {
        final payload = Uint8List.fromList(utf8.encode('$convId|$counter|${env['c']}'));
        final ok = await keys.verify(
          publicKeyB64: activeContact!.ed25519PublicKey,
          message: payload,
          signatureB64: env['sig'] as String,
        );
        if (!ok) return;
      }

      final msg = Message(
        id: env['id'] as String,
        conversationId: convId,
        senderId: senderId,
        recipientId: env['to'] as String,
        type: MessageType.values.firstWhere((e) => e.name == env['type']),
        text: plain,
        createdAt: DateTime.fromMillisecondsSinceEpoch(env['ts'] as int),
        status: MessageStatus.delivered,
        nonceCounter: counter,
        signature: env['sig'] as String?,
      );
      await chat.insertMessage(msg);
      _incoming.add(msg);
    } catch (_) {
    }
  }

  Future<Message> sendText({
    required String conversationId,
    required String text,
  }) async {
    if (self == null || activeContact == null || peer == null) {
      throw StateError('no active session');
    }
    final ck = await keys.loadConversationKey(conversationId);
    if (ck == null) throw StateError('no conversation key');
    final counter = await chat.nextCounter(conversationId);
    final id = _uuid.v4();
    final enc = await crypto.aesEncrypt(plaintext: text, keyB64: ck.aesKeyBase64);
    final sigPayload = Uint8List.fromList(utf8.encode('$conversationId|$counter|${enc.cipherB64}'));
    final sig = await keys.sign(sigPayload);
    final env = {
      'v': 1,
      'id': id,
      'conv': conversationId,
      'from': self!.id,
      'to': activeContact!.id,
      'type': MessageType.text.name,
      'ts': DateTime.now().millisecondsSinceEpoch,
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
      createdAt: DateTime.now(),
      status: MessageStatus.sent,
      nonceCounter: counter,
      signature: sig,
    );
    await chat.insertMessage(msg);
    return msg;
  }
}
