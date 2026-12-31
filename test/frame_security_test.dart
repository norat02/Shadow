import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shadowchat_zero_max/crypto/crypto_service.dart';
import 'package:shadowchat_zero_max/crypto/key_manager.dart';
import 'package:shadowchat_zero_max/crypto/keystore_service.dart';
import 'package:shadowchat_zero_max/models/contact.dart';
import 'package:shadowchat_zero_max/models/conversation.dart';
import 'package:shadowchat_zero_max/models/message.dart';
import 'package:shadowchat_zero_max/qr/qr_pairing_service.dart';
import 'package:shadowchat_zero_max/services/chat_service.dart';
import 'package:shadowchat_zero_max/services/contact_service.dart';
import 'package:shadowchat_zero_max/services/frame_security.dart';
import 'package:shadowchat_zero_max/services/group_service.dart';
import 'package:shadowchat_zero_max/services/session_service.dart';
import 'package:shadowchat_zero_max/storage/database_service.dart';

class _MemoryKeystore extends KeystoreService {
  final Map<String, String> _values = {};

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _values.clear();
  }

  @override
  Future<bool> containsKey(String key) async => _values.containsKey(key);
}

void main() {
  final crypto = CryptoService();

  late Directory tempDir;
  late DatabaseService db;
  late ChatService chat;
  late ContactService contacts;
  late GroupService groups;
  late KeyManager keys;
  late SessionService session;

  late ({String publicKeyB64, String privateKeyB64}) aliceEd;
  late ({String publicKeyB64, String privateKeyB64}) bobEd;
  late String convKey;

  Future<Map<String, dynamic>> signFrame({
    required String kind,
    required String id,
    required String conv,
    required String from,
    required String to,
    required int counter,
    required String privateKeyB64,
    String? ciphertext,
    bool includeSig = true,
    bool legacyText = false,
  }) async {
    final env = <String, dynamic>{
      'v': 2,
      'kind': kind,
      'sigv': FrameVerifier.sigVersion,
      'id': id,
      'conv': conv,
      'from': from,
      'to': to,
      'counter': counter,
    };
    if (ciphertext != null) env['c'] = ciphertext;
    if (includeSig) {
      final payload = legacyText
          ? FrameVerifier.legacyTextPayload(
              conv: conv,
              counter: counter,
              ciphertext: ciphertext ?? '',
            )
          : FrameVerifier.signaturePayload(
              kind: kind,
              id: id,
              conv: conv,
              from: from,
              to: to,
              counter: counter,
              ciphertext: ciphertext,
            );
      env['sig'] = await crypto.ed25519Sign(
        privateKeyB64: privateKeyB64,
        message: Uint8List.fromList(utf8.encode(payload)),
      );
    }
    if (legacyText) {
      env.remove('kind');
      env.remove('sigv');
    }
    return env;
  }

  Future<Map<String, dynamic>> encryptedFrame({
    required String id,
    required String conv,
    required int counter,
    required Map<String, dynamic> payload,
    String from = 'alice',
    String to = 'me',
    String? signerPrivateKey,
    bool includeSig = true,
    bool legacy = false,
  }) async {
    final enc = await crypto.aesEncrypt(
      plaintext: jsonEncode({'_sc': 1, ...payload}),
      keyB64: convKey,
    );
    final env = await signFrame(
      kind: 'msg',
      id: id,
      conv: conv,
      from: from,
      to: to,
      counter: counter,
      privateKeyB64: signerPrivateKey ?? aliceEd.privateKeyB64,
      ciphertext: enc.cipherB64,
      includeSig: includeSig,
      legacyText: legacy,
    );
    env.addAll({
      'type': 'text',
      'ts': DateTime.now().millisecondsSinceEpoch,
      'c': enc.cipherB64,
      'n': enc.nonceB64,
      'm': enc.macB64,
    });
    return env;
  }

  Future<Message> insertMessage({
    required String id,
    String conv = 'conv_alice',
    String sender = 'alice',
    String text = 'hello',
    int counter = 1,
  }) async {
    final msg = Message(
      id: id,
      conversationId: conv,
      senderId: sender,
      recipientId: 'me',
      type: MessageType.text,
      text: text,
      createdAt: DateTime.now(),
      status: MessageStatus.delivered,
      nonceCounter: counter,
    );
    await chat.insertMessage(msg);
    return msg;
  }

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('shadow_sec_');
    final keystore = _MemoryKeystore();
    db = DatabaseService(
      keystore: keystore,
      pathOverride: p.join(tempDir.path, 'test.db'),
    );
    chat = ChatService(db);
    contacts = ContactService(db);
    groups = GroupService(db);
    keys = KeyManager(crypto: crypto, keystore: keystore);
    session = SessionService(
      keys: keys,
      crypto: crypto,
      chat: chat,
      contacts: contacts,
      qr: QrPairingService(),
      groups: groups,
    );

    aliceEd = await crypto.generateEd25519KeyPair();
    bobEd = await crypto.generateEd25519KeyPair();
    final aliceX = await crypto.generateX25519KeyPair();
    final bobX = await crypto.generateX25519KeyPair();
    await contacts.upsert(Contact(
      id: 'alice',
      displayName: 'Alice',
      ed25519PublicKey: aliceEd.publicKeyB64,
      x25519PublicKey: aliceX.publicKeyB64,
      addedAt: DateTime.now(),
    ));
    await contacts.upsert(Contact(
      id: 'bob',
      displayName: 'Bob',
      ed25519PublicKey: bobEd.publicKeyB64,
      x25519PublicKey: bobX.publicKeyB64,
      addedAt: DateTime.now(),
    ));

    convKey = await crypto.generateAesKeyB64();
    await keys.storeConversationKey('conv_alice', convKey);
    await chat.upsertConversation(
        const Conversation(id: 'conv_alice', contactId: 'alice'));
  });

  tearDown(() async {
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  group('FrameVerifier', () {
    test('valid new frame verifies; forged or tampered frame fails', () async {
      final env = await signFrame(
        kind: 'msg',
        id: 'm1',
        conv: 'conv_alice',
        from: 'alice',
        to: 'me',
        counter: 10,
        ciphertext: 'cipher',
        privateKeyB64: aliceEd.privateKeyB64,
      );
      final verifier = FrameVerifier(crypto);
      expect(
        await verifier.verify(
          env: env,
          publicKeyB64: aliceEd.publicKeyB64,
          kind: 'msg',
        ),
        isTrue,
      );

      // Forged with another identity's key.
      final forged = await signFrame(
        kind: 'msg',
        id: 'm1',
        conv: 'conv_alice',
        from: 'alice',
        to: 'me',
        counter: 11,
        ciphertext: 'cipher',
        privateKeyB64: bobEd.privateKeyB64,
      );
      expect(
        await verifier.verify(
          env: forged,
          publicKeyB64: aliceEd.publicKeyB64,
          kind: 'msg',
        ),
        isFalse,
      );

      // Tampered signed field.
      final tampered = Map<String, dynamic>.from(env);
      tampered['counter'] = 99;
      expect(
        await verifier.verify(
          env: tampered,
          publicKeyB64: aliceEd.publicKeyB64,
          kind: 'msg',
        ),
        isFalse,
      );
    });

    test('missing signature is rejected', () async {
      final env = await signFrame(
        kind: 'msg',
        id: 'm1',
        conv: 'conv_alice',
        from: 'alice',
        to: 'me',
        counter: 10,
        ciphertext: 'cipher',
        privateKeyB64: aliceEd.privateKeyB64,
        includeSig: false,
      );
      expect(
        await FrameVerifier(crypto).verify(
          env: env,
          publicKeyB64: aliceEd.publicKeyB64,
          kind: 'msg',
        ),
        isFalse,
      );
    });

    test('legacy frame with old signature still verifies', () async {
      final env = await signFrame(
        kind: 'msg',
        id: 'm1',
        conv: 'conv_alice',
        from: 'alice',
        to: 'me',
        counter: 10,
        ciphertext: 'cipher',
        privateKeyB64: aliceEd.privateKeyB64,
        legacyText: true,
      );
      expect(
        await FrameVerifier(crypto).verify(
          env: env,
          publicKeyB64: aliceEd.publicKeyB64,
          kind: 'msg',
        ),
        isTrue,
      );
    });
  });

  group('sender binding and membership', () {
    test('from must match the data channel peer', () async {
      final env = await signFrame(
        kind: 'msg',
        id: 'm1',
        conv: 'conv_alice',
        from: 'alice',
        to: 'me',
        counter: 10,
        ciphertext: 'cipher',
        privateKeyB64: aliceEd.privateKeyB64,
      );
      expect(FramePolicy.senderForPeer(env, 'alice'), 'alice');
      expect(FramePolicy.senderForPeer(env, 'bob'), isNull);
    });

    test('unknown sender contact means frame is dropped', () async {
      await insertMessage(id: 'm1');
      final env = await encryptedFrame(
        id: 'm1',
        conv: 'conv_alice',
        counter: 500000000000001,
        payload: {'edit_of': 'm1', 'text': 'hacked'},
      );
      await session.handleWireMessage(jsonEncode(env), 'ghost');
      expect((await chat.messageById('m1'))!.text, 'hello');
    });
  });

  group('message updates', () {
    test('author edit is accepted, other user edit is rejected', () async {
      await insertMessage(id: 'm1', sender: 'alice');
      final own = await encryptedFrame(
        id: 'm1',
        conv: 'conv_alice',
        counter: 500000000000001,
        payload: {'edit_of': 'm1', 'text': 'edited'},
      );
      await session.handleWireMessage(jsonEncode(own), 'alice');
      expect((await chat.messageById('m1'))!.text, 'edited');

      // Bob sends a validly signed edit for Alice's message.
      final other = await encryptedFrame(
        id: 'm1',
        conv: 'conv_alice',
        counter: 500000000000002,
        payload: {'edit_of': 'm1', 'text': 'by bob'},
        from: 'bob',
        signerPrivateKey: bobEd.privateKeyB64,
      );
      await session.handleWireMessage(jsonEncode(other), 'bob');
      expect((await chat.messageById('m1'))!.text, 'edited');
    });

    test('edit targeting a message in another conversation is rejected',
        () async {
      await chat.upsertConversation(
          const Conversation(id: 'conv_bob', contactId: 'bob'));
      await keys.storeConversationKey('conv_bob', convKey);
      await insertMessage(id: 'm2', conv: 'conv_bob', sender: 'alice');
      final env = await encryptedFrame(
        id: 'm2',
        conv: 'conv_alice',
        counter: 500000000000003,
        payload: {'edit_of': 'm2', 'text': 'cross conv'},
      );
      await session.handleWireMessage(jsonEncode(env), 'alice');
      expect((await chat.messageById('m2'))!.text, 'hello');
    });

    test('replayed update counter is rejected', () async {
      await insertMessage(id: 'm1', sender: 'alice');
      const counter = 500000000000004;
      final first = await encryptedFrame(
        id: 'm1',
        conv: 'conv_alice',
        counter: counter,
        payload: {'edit_of': 'm1', 'text': 'first'},
      );
      await session.handleWireMessage(jsonEncode(first), 'alice');
      expect((await chat.messageById('m1'))!.text, 'first');

      // Same counter, different content and a fresh valid signature.
      final replay = await encryptedFrame(
        id: 'm1',
        conv: 'conv_alice',
        counter: counter,
        payload: {'edit_of': 'm1', 'text': 'second'},
      );
      await session.handleWireMessage(jsonEncode(replay), 'alice');
      expect((await chat.messageById('m1'))!.text, 'first');
    });

    test('legacy queued update with old signature is accepted', () async {
      await insertMessage(id: 'm1', sender: 'alice');
      final env = await encryptedFrame(
        id: 'm1',
        conv: 'conv_alice',
        counter: 500000000000005,
        payload: {'edit_of': 'm1', 'text': 'legacy'},
        legacy: true,
      );
      await session.handleWireMessage(jsonEncode(env), 'alice');
      expect((await chat.messageById('m1'))!.text, 'legacy');
    });
  });

  group('delete permissions', () {
    test('direct chat: author can delete, other user cannot', () async {
      await insertMessage(id: 'm1', sender: 'alice');
      final byBob = await signFrame(
        kind: 'msg_delete',
        id: 'm1',
        conv: 'conv_alice',
        from: 'bob',
        to: 'me',
        counter: 500000000000010,
        privateKeyB64: bobEd.privateKeyB64,
      );
      // Bob is not the conversation partner of conv_alice.
      await session.handleWireMessage(jsonEncode(byBob), 'bob');
      expect(await chat.messageById('m1'), isNotNull);

      final byAlice = await signFrame(
        kind: 'msg_delete',
        id: 'm1',
        conv: 'conv_alice',
        from: 'alice',
        to: 'me',
        counter: 500000000000011,
        privateKeyB64: aliceEd.privateKeyB64,
      );
      await session.handleWireMessage(jsonEncode(byAlice), 'alice');
      expect(await chat.messageById('m1'), isNull);
    });

    test('group: owner can delete member message, member cannot delete owner',
        () async {
      final group = await groups.createGroup(
        name: 'G',
        ownerId: 'alice',
        memberContactIds: ['bob'],
      );
      final convId = 'group_${group.id}';
      await keys.storeConversationKey(convId, convKey);
      await chat.upsertConversation(Conversation(
        id: convId,
        groupId: group.id,
        isGroup: true,
      ));
      await insertMessage(id: 'bobMsg', conv: convId, sender: 'bob');
      await insertMessage(id: 'aliceMsg', conv: convId, sender: 'alice');

      // Member Bob tries to delete Alice's message.
      final bobDelete = await signFrame(
        kind: 'msg_delete',
        id: 'aliceMsg',
        conv: convId,
        from: 'bob',
        to: group.id,
        counter: 500000000000012,
        privateKeyB64: bobEd.privateKeyB64,
      );
      await session.handleWireMessage(jsonEncode(bobDelete), 'bob');
      expect(await chat.messageById('aliceMsg'), isNotNull);

      // Owner Alice deletes Bob's message.
      final ownerDelete = await signFrame(
        kind: 'msg_delete',
        id: 'bobMsg',
        conv: convId,
        from: 'alice',
        to: group.id,
        counter: 500000000000013,
        privateKeyB64: aliceEd.privateKeyB64,
      );
      await session.handleWireMessage(jsonEncode(ownerDelete), 'alice');
      expect(await chat.messageById('bobMsg'), isNull);

      // Wrong conversation: deleting a direct message via group conv.
      await insertMessage(id: 'directMsg', conv: 'conv_alice', sender: 'alice');
      final wrongConv = await signFrame(
        kind: 'msg_delete',
        id: 'directMsg',
        conv: convId,
        from: 'alice',
        to: group.id,
        counter: 500000000000014,
        privateKeyB64: aliceEd.privateKeyB64,
      );
      await session.handleWireMessage(jsonEncode(wrongConv), 'alice');
      expect(await chat.messageById('directMsg'), isNotNull);
    });
  });

  group('group settings lock', () {
    test('members can change settings until the owner locks it', () async {
      final group = await groups.createGroup(
        name: 'G',
        ownerId: 'alice',
        memberContactIds: ['bob'],
      );
      final convId = 'group_${group.id}';
      await keys.storeConversationKey(convId, convKey);
      await chat.upsertConversation(Conversation(
        id: convId,
        groupId: group.id,
        isGroup: true,
      ));

      Future<Map<String, dynamic>> settings({
        required String from,
        required String key,
        required int counter,
        required int ttl,
      }) async {
        final env = await signFrame(
          kind: 'chat_settings',
          id: 's$counter',
          conv: convId,
          from: from,
          to: group.id,
          counter: counter,
          privateKeyB64: key,
        );
        env.addAll({'restrict_saving': 1, 'ttl': ttl});
        return env;
      }

      // Member Bob changes settings while unlocked.
      await session.handleWireMessage(
        jsonEncode(await settings(
          from: 'bob',
          key: bobEd.privateKeyB64,
          counter: 500000000000020,
          ttl: 60,
        )),
        'bob',
      );
      expect((await chat.getConversation(convId))!.ttlSeconds, 60);

      // Owner sends lock frame.
      final lock = await signFrame(
        kind: 'group_lock',
        id: 'lock1',
        conv: convId,
        from: 'alice',
        to: group.id,
        counter: 500000000000021,
        privateKeyB64: aliceEd.privateKeyB64,
      );
      lock['locked'] = 1;
      await session.handleWireMessage(jsonEncode(lock), 'alice');
      expect((await groups.getGroup(group.id))!.settingsLocked, isTrue);

      // Member Bob is now rejected.
      await session.handleWireMessage(
        jsonEncode(await settings(
          from: 'bob',
          key: bobEd.privateKeyB64,
          counter: 500000000000022,
          ttl: 120,
        )),
        'bob',
      );
      expect((await chat.getConversation(convId))!.ttlSeconds, 60);

      // Owner can still change settings.
      await session.handleWireMessage(
        jsonEncode(await settings(
          from: 'alice',
          key: aliceEd.privateKeyB64,
          counter: 500000000000023,
          ttl: 120,
        )),
        'alice',
      );
      expect((await chat.getConversation(convId))!.ttlSeconds, 120);
    });
  });

  group('pending queue resend after reconnect', () {
    test('frames stay queued while closed and flush once open', () async {
      await chat.queuePendingUpdate('d:conv_alice', 'frame-1');
      await chat.queuePendingUpdate('d:conv_alice', 'frame-2');

      final sent = <String>[];
      final flushing = <String>{};
      var open = false;

      await flushPendingUpdates(
        target: 'd:conv_alice',
        isOpen: () => open,
        send: sent.add,
        chat: chat,
        flushing: flushing,
      );
      expect(sent, isEmpty);
      expect((await chat.pendingUpdatesFor('d:conv_alice')).length, 2);

      open = true;
      await flushPendingUpdates(
        target: 'd:conv_alice',
        isOpen: () => open,
        send: sent.add,
        chat: chat,
        flushing: flushing,
      );
      expect(sent, ['frame-1', 'frame-2']);
      expect(await chat.pendingUpdatesFor('d:conv_alice'), isEmpty);
    });
  });
}
