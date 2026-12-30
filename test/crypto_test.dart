import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadowchat_zero_max/crypto/crypto_service.dart';
import 'package:shadowchat_zero_max/crypto/key_manager.dart';

void main() {
  final crypto = CryptoService();

  test('AES-256-GCM roundtrip (text)', () async {
    final key = await crypto.generateAesKeyB64();
    final enc = await crypto.aesEncrypt(plaintext: 'hello', keyB64: key);
    final dec = await crypto.aesDecrypt(
      cipherB64: enc.cipherB64,
      nonceB64: enc.nonceB64,
      macB64: enc.macB64,
      keyB64: key,
    );
    expect(dec, 'hello');
  });

  test('AES-256-GCM roundtrip (bytes) and tamper detection', () async {
    final key = await crypto.generateAesKeyB64();
    final data = Uint8List.fromList([1, 2, 3, 4, 5]);
    final enc = await crypto.aesEncryptBytes(plaintext: data, keyB64: key);
    final dec = await crypto.aesDecryptBytes(
      cipherB64: enc.cipherB64,
      nonceB64: enc.nonceB64,
      macB64: enc.macB64,
      keyB64: key,
    );
    expect(dec, data);
    // tamper
    expect(
      () => crypto.aesDecryptBytes(
        cipherB64: base64Encode([0]),
        nonceB64: enc.nonceB64,
        macB64: enc.macB64,
        keyB64: key,
      ),
      throwsA(anything),
    );
  });

  test('X25519 shared secret is symmetric', () async {
    final a = await crypto.generateX25519KeyPair();
    final b = await crypto.generateX25519KeyPair();
    final s1 = await crypto.computeSharedSecret(
      myPrivateKeyB64: a.privateKeyB64,
      peerPublicKeyB64: b.publicKeyB64,
    );
    final s2 = await crypto.computeSharedSecret(
      myPrivateKeyB64: b.privateKeyB64,
      peerPublicKeyB64: a.publicKeyB64,
    );
    expect(s1, s2);
    expect(s1.length, 32);
  });

  test('Ed25519 sign/verify', () async {
    final kp = await crypto.generateEd25519KeyPair();
    final msg = Uint8List.fromList(utf8.encode('msg'));
    final sig = await crypto.ed25519Sign(
      privateKeyB64: kp.privateKeyB64,
      message: msg,
    );
    expect(
      await crypto.ed25519Verify(
        publicKeyB64: kp.publicKeyB64,
        message: msg,
        signatureB64: sig,
      ),
      isTrue,
    );
    expect(
      await crypto.ed25519Verify(
        publicKeyB64: kp.publicKeyB64,
        message: Uint8List.fromList(utf8.encode('other')),
        signatureB64: sig,
      ),
      isFalse,
    );
  });

  test('conversation key derivation symmetric via HKDF', () async {
    final a = await crypto.generateX25519KeyPair();
    final b = await crypto.generateX25519KeyPair();
    final sharedA = await crypto.computeSharedSecret(
      myPrivateKeyB64: a.privateKeyB64,
      peerPublicKeyB64: b.publicKeyB64,
    );
    final sharedB = await crypto.computeSharedSecret(
      myPrivateKeyB64: b.privateKeyB64,
      peerPublicKeyB64: a.publicKeyB64,
    );
    final keyA = await crypto.deriveConversationKeyB64(
      sharedSecret: sharedA,
      info: 'conv_test',
    );
    final keyB = await crypto.deriveConversationKeyB64(
      sharedSecret: sharedB,
      info: 'conv_test',
    );
    expect(keyA, keyB);
  });
}
