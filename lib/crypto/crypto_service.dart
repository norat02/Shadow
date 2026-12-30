import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

class CryptoService {
  final X25519 _x25519 = X25519();
  final Ed25519 _ed25519 = Ed25519();
  final AesGcm _aes = AesGcm.with256bits();

  Future<({String publicKeyB64, String privateKeyB64})> generateX25519KeyPair() async {
    final kp = await _x25519.newKeyPair();
    final pub = await kp.extractPublicKey();
    final priv = await kp.extractPrivateKeyBytes();
    return (
      publicKeyB64: base64Encode(pub.bytes),
      privateKeyB64: base64Encode(priv),
    );
  }

  Future<Uint8List> computeSharedSecret({
    required String myPrivateKeyB64,
    required String peerPublicKeyB64,
  }) async {
    final privBytes = base64Decode(myPrivateKeyB64);
    final peerPubBytes = base64Decode(peerPublicKeyB64);
    final kp = await _x25519.newKeyPairFromSeed(privBytes);
    final peerPub = SimplePublicKey(peerPubBytes, type: KeyPairType.x25519);
    final secret = await _x25519.sharedSecretKey(
      keyPair: kp,
      remotePublicKey: peerPub,
    );
    final bytes = await secret.extractBytes();
    return Uint8List.fromList(bytes);
  }

  Future<String> x25519PublicKeyFromPrivate(String privateKeyB64) async {
    final kp = await _x25519.newKeyPairFromSeed(base64Decode(privateKeyB64));
    final pub = await kp.extractPublicKey();
    return base64Encode(pub.bytes);
  }

  Future<({String publicKeyB64, String privateKeyB64})> generateEd25519KeyPair() async {
    final kp = await _ed25519.newKeyPair();
    final pub = await kp.extractPublicKey();
    final priv = await kp.extractPrivateKeyBytes();
    return (
      publicKeyB64: base64Encode(pub.bytes),
      privateKeyB64: base64Encode(priv),
    );
  }

  Future<String> ed25519Sign({
    required String privateKeyB64,
    required Uint8List message,
  }) async {
    final kp = await _ed25519.newKeyPairFromSeed(base64Decode(privateKeyB64));
    final sig = await _ed25519.sign(message, keyPair: kp);
    return base64Encode(sig.bytes);
  }

  Future<bool> ed25519Verify({
    required String publicKeyB64,
    required Uint8List message,
    required String signatureB64,
  }) async {
    try {
      final pubBytes = base64Decode(publicKeyB64);
      final pub = SimplePublicKey(pubBytes, type: KeyPairType.ed25519);
      final sig = Signature(base64Decode(signatureB64), publicKey: pub);
      return await _ed25519.verify(message, signature: sig);
    } catch (_) {
      return false;
    }
  }

  Future<String> generateAesKeyB64() async {
    final key = await _aes.newSecretKey();
    final bytes = await key.extractBytes();
    return base64Encode(bytes);
  }

  Future<({String cipherB64, String nonceB64, String macB64})> aesEncrypt({
    required String plaintext,
    required String keyB64,
  }) async {
    final keyBytes = base64Decode(keyB64);
    final secretKey = SecretKey(keyBytes);
    final nonce = _aes.newNonce();
    final box = await _aes.encrypt(
      utf8.encode(plaintext),
      secretKey: secretKey,
      nonce: nonce,
    );
    return (
      cipherB64: base64Encode(box.cipherText),
      nonceB64: base64Encode(box.nonce),
      macB64: base64Encode(box.mac.bytes),
    );
  }

  Future<String> aesDecrypt({
    required String cipherB64,
    required String nonceB64,
    required String macB64,
    required String keyB64,
  }) async {
    final keyBytes = base64Decode(keyB64);
    final secretKey = SecretKey(keyBytes);
    final box = SecretBox(
      base64Decode(cipherB64),
      nonce: base64Decode(nonceB64),
      mac: Mac(base64Decode(macB64)),
    );
    final plain = await _aes.decrypt(box, secretKey: secretKey);
    return utf8.decode(plain);
  }

  Future<({String cipherB64, String nonceB64, String macB64})> aesEncryptBytes({
    required Uint8List plaintext,
    required String keyB64,
  }) async {
    final keyBytes = base64Decode(keyB64);
    final secretKey = SecretKey(keyBytes);
    final nonce = _aes.newNonce();
    final box = await _aes.encrypt(plaintext, secretKey: secretKey, nonce: nonce);
    return (
      cipherB64: base64Encode(box.cipherText),
      nonceB64: base64Encode(box.nonce),
      macB64: base64Encode(box.mac.bytes),
    );
  }

  Future<Uint8List> aesDecryptBytes({
    required String cipherB64,
    required String nonceB64,
    required String macB64,
    required String keyB64,
  }) async {
    final keyBytes = base64Decode(keyB64);
    final secretKey = SecretKey(keyBytes);
    final box = SecretBox(
      base64Decode(cipherB64),
      nonce: base64Decode(nonceB64),
      mac: Mac(base64Decode(macB64)),
    );
    final plain = await _aes.decrypt(box, secretKey: secretKey);
    return Uint8List.fromList(plain);
  }

  Future<String> deriveConversationKeyB64({
    required Uint8List sharedSecret,
    required String info,
  }) async {
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final derived = await hkdf.deriveKey(
      secretKey: SecretKey(sharedSecret),
      nonce: const <int>[],
      info: utf8.encode(info),
    );
    final bytes = await derived.extractBytes();
    return base64Encode(bytes);
  }

  Uint8List randomBytes(int n) {
    final r = Random.secure();
    final out = Uint8List(n);
    for (var i = 0; i < n; i++) { out[i] = r.nextInt(256); }
    return out;
  }
}
