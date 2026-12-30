import 'package:flutter/services.dart';

import '../crypto/keystore_service.dart';

/// Controls Android FLAG_SECURE (block screenshots / screen recording).
/// Can block the whole app via a setting or a single sensitive screen.
class ScreenshotGuard {
  final KeystoreService keystore;
  static const _channel = MethodChannel('shadowchat/secure');
  static const _key = 'block_screenshots';

  bool _blockAll = false;
  int _locks = 0;

  ScreenshotGuard(this.keystore);

  bool get blockAll => _blockAll;

  Future<void> init() async {
    _blockAll = (await keystore.read(_key)) == '1';
    await _apply();
  }

  Future<void> setBlockAll(bool value) async {
    _blockAll = value;
    await keystore.write(_key, value ? '1' : '0');
    await _apply();
  }

  Future<void> pushLock() async {
    _locks++;
    await _apply();
  }

  Future<void> popLock() async {
    if (_locks > 0) _locks--;
    await _apply();
  }

  Future<void> _apply() async {
    try {
      await _channel.invokeMethod((_blockAll || _locks > 0) ? 'on' : 'off');
    } catch (_) {}
  }
}
