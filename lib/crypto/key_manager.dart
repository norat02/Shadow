import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../models/identity.dart';
import '../models/key_bundle.dart';
import 'crypto_service.dart';
import 'keystore_service.dart';

class KeyManager {
  final CryptoService crypto;
  final KeystoreService keystore;
  final _uuid = const Uuid();

  KeyManager({required this.crypto, required this.keystore});

  Future<Identity> createIdentity(String displayName) async {
    final x = await crypto.generateX25519KeyPair();
    final e = await crypto.generateEd25519KeyPair();
    await keystore.write('id_x25519_priv', x.privateKeyB64);
    await keystore.write('id_ed25519_priv', e.privateKeyB64);
    await keystore.write('id_x25519_pub', x.publicKeyB64);
    await keystore.write('id_ed25519_pub', e.publicKeyB64);
    final id = Identity(
      id: _uuid.v4(),
      displayName: displayName,
      ed25519PublicKey: e.publicKeyB64,
      x25519PublicKey: x.publicKeyB64,
      createdAt: DateTime.now(),
    );
    await keystore.write('id_uuid', id.id);
    await keystore.write('id_name', displayName);
    return id;
  }

  Future<Identity?> loadIdentity() async {
    final id = await keystore.read('id_uuid');
    if (id == null) return null;
    final name = await keystore.read('id_name');
    final edPub = await keystore.read('id_ed25519_pub');
    final xPub = await keystore.read('id_x25519_pub');
    if (name == null || edPub == null || xPub == null) return null;
    return Identity(
      id: id,
      displayName: name,
      ed25519PublicKey: edPub,
      x25519PublicKey: xPub,
      createdAt: DateTime.now(),
    );
  }

  Future<String> getIdentityPrivateKey(String kind) async {
    final v = await keystore.read('id_${kind}_priv');
    if (v == null) throw StateError('missing identity key $kind');
    return v;
  }

  Future<bool> hasIdentity() async => (await keystore.read('id_uuid')) != null;

  Future<void> wipeIdentity() async => keystore.deleteAll();

  Future<ConversationKey> createConversationKey(String conversationId) async {
    final key = await crypto.generateAesKeyB64();
    final ck = ConversationKey(
      conversationId: conversationId,
      aesKeyBase64: key,
      generation: 1,
      createdAt: DateTime.now(),
    );
    await keystore.write('ck_$conversationId', _encodeCk(ck));
    return ck;
  }

  /// Persist a conversation key received from a peer (e.g. a group key).
  Future<void> storeConversationKey(
      String conversationId, String aesKeyB64) async {
    final ck = ConversationKey(
      conversationId: conversationId,
      aesKeyBase64: aesKeyB64,
      generation: 1,
      createdAt: DateTime.now(),
    );
    await keystore.write('ck_$conversationId', _encodeCk(ck));
  }

  Future<ConversationKey?> loadConversationKey(String conversationId) async {
    final raw = await keystore.read('ck_$conversationId');
    if (raw == null) return null;
    return _decodeCk(raw);
  }

  Future<ConversationKey> rotateConversationKey(String conversationId) async {
    final old = await loadConversationKey(conversationId);
    final gen = (old?.generation ?? 0) + 1;
    final key = await crypto.generateAesKeyB64();
    final ck = ConversationKey(
      conversationId: conversationId,
      aesKeyBase64: key,
      generation: gen,
      createdAt: DateTime.now(),
    );
    await keystore.write('ck_$conversationId', _encodeCk(ck));
    await keystore.write(
        'ck_${conversationId}_revoked_gen', '${old?.generation ?? 0}');
    return ck;
  }

  Future<void> revokeConversationKey(String conversationId) async {
    final ck = await loadConversationKey(conversationId);
    if (ck == null) return;
    await keystore.write(
      'ck_$conversationId',
      _encodeCk(ConversationKey(
        conversationId: ck.conversationId,
        aesKeyBase64: ck.aesKeyBase64,
        generation: ck.generation,
        createdAt: ck.createdAt,
        revoked: true,
      )),
    );
  }

  String _encodeCk(ConversationKey ck) => base64Encode(
        utf8.encode(
            '${ck.conversationId}|${ck.aesKeyBase64}|${ck.generation}|${ck.createdAt.millisecondsSinceEpoch}|${ck.revoked ? 1 : 0}'),
      );

  ConversationKey _decodeCk(String raw) {
    final parts = utf8.decode(base64Decode(raw)).split('|');
    return ConversationKey(
      conversationId: parts[0],
      aesKeyBase64: parts[1],
      generation: int.parse(parts[2]),
      createdAt: DateTime.fromMillisecondsSinceEpoch(int.parse(parts[3])),
      revoked: parts[4] == '1',
    );
  }

  Future<ConversationKey> deriveConversationKeyFromPeer({
    required String conversationId,
    required String peerX25519PublicKeyB64,
  }) async {
    final myPriv = await getIdentityPrivateKey('x25519');
    final shared = await crypto.computeSharedSecret(
      myPrivateKeyB64: myPriv,
      peerPublicKeyB64: peerX25519PublicKeyB64,
    );
    final derivedB64 = await crypto.deriveConversationKeyB64(
      sharedSecret: shared,
      info: conversationId,
    );
    final ck = ConversationKey(
      conversationId: conversationId,
      aesKeyBase64: derivedB64,
      generation: 1,
      createdAt: DateTime.now(),
    );
    await keystore.write('ck_$conversationId', _encodeCk(ck));
    return ck;
  }

  Future<String> sign(Uint8List message) async {
    final priv = await getIdentityPrivateKey('ed25519');
    return crypto.ed25519Sign(privateKeyB64: priv, message: message);
  }

  Future<bool> verify({
    required String publicKeyB64,
    required Uint8List message,
    required String signatureB64,
  }) =>
      crypto.ed25519Verify(
        publicKeyB64: publicKeyB64,
        message: message,
        signatureB64: signatureB64,
      );
}
