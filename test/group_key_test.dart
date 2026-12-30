import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadowchat_zero_max/crypto/crypto_service.dart';

/// Simulates group key distribution + group message decryption between two
/// identities (owner A and member B). Mirrors SessionService logic.
void main() {
  final crypto = CryptoService();

  Future<String> wrapKey(String myXPriv, String otherXPub, String groupId) async {
    final shared = await crypto.computeSharedSecret(
      myPrivateKeyB64: myXPriv,
      peerPublicKeyB64: otherXPub,
    );
    return crypto.deriveConversationKeyB64(
      sharedSecret: shared,
      info: 'group_key|$groupId',
    );
  }

  test('owner distributes group key, member decrypts group message', () async {
    // Identities
    final ax = await crypto.generateX25519KeyPair();
    final ae = await crypto.generateEd25519KeyPair();
    final bx = await crypto.generateX25519KeyPair();

    const groupId = 'g1';
    const convId = 'group_$groupId';

    // Owner creates the group key.
    final groupKey = await crypto.generateAesKeyB64();

    // Owner encrypts the group key to member B using X25519 wrap key.
    final wrapA = await wrapKey(ax.privateKeyB64, bx.publicKeyB64, groupId);
    final keyEnv = await crypto.aesEncrypt(
      plaintext: groupKey,
      keyB64: wrapA,
    );
    final keySig = await crypto.ed25519Sign(
      privateKeyB64: ae.privateKeyB64,
      message: Uint8List.fromList(
          utf8.encode('group_key|$convId|${keyEnv.cipherB64}')),
    );

    // Member B verifies owner signature and decrypts the group key.
    expect(
      await crypto.ed25519Verify(
        publicKeyB64: ae.publicKeyB64,
        message: Uint8List.fromList(
            utf8.encode('group_key|$convId|${keyEnv.cipherB64}')),
        signatureB64: keySig,
      ),
      isTrue,
    );
    final wrapB = await wrapKey(bx.privateKeyB64, ax.publicKeyB64, groupId);
    expect(wrapA, wrapB);
    final receivedGroupKey = await crypto.aesDecrypt(
      cipherB64: keyEnv.cipherB64,
      nonceB64: keyEnv.nonceB64,
      macB64: keyEnv.macB64,
      keyB64: wrapB,
    );
    expect(receivedGroupKey, groupKey);

    // Owner sends a group message encrypted with the group key.
    const counter = 1;
    const plaintext = 'xin chao ca nhom';
    final msgEnv = await crypto.aesEncrypt(
      plaintext: plaintext,
      keyB64: groupKey,
    );
    final msgSig = await crypto.ed25519Sign(
      privateKeyB64: ae.privateKeyB64,
      message: Uint8List.fromList(
          utf8.encode('$convId|$counter|${msgEnv.cipherB64}')),
    );

    // Member B verifies and decrypts with the received group key.
    expect(
      await crypto.ed25519Verify(
        publicKeyB64: ae.publicKeyB64,
        message: Uint8List.fromList(
            utf8.encode('$convId|$counter|${msgEnv.cipherB64}')),
        signatureB64: msgSig,
      ),
      isTrue,
    );
    final dec = await crypto.aesDecrypt(
      cipherB64: msgEnv.cipherB64,
      nonceB64: msgEnv.nonceB64,
      macB64: msgEnv.macB64,
      keyB64: receivedGroupKey,
    );
    expect(dec, plaintext);

    // Member B replies; owner decrypts with the same group key.
    final replyEnv = await crypto.aesEncrypt(
      plaintext: 'chao owner',
      keyB64: groupKey,
    );
    final reply = await crypto.aesDecrypt(
      cipherB64: replyEnv.cipherB64,
      nonceB64: replyEnv.nonceB64,
      macB64: replyEnv.macB64,
      keyB64: groupKey,
    );
    expect(reply, 'chao owner');
  });
}
