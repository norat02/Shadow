import 'dart:async';

import 'package:flutter/widgets.dart';

import '../crypto/keystore_service.dart';

class AutoLockService extends ChangeNotifier with WidgetsBindingObserver {
  final KeystoreService keystore;

  static const _enabledKey = 'auto_lock_enabled';
  static const _pinKey = 'auto_lock_pin';
  static const _timeoutKey = 'auto_lock_timeout_seconds';

  bool _enabled = false;
  bool _locked = false;
  String? _pin;
  int _timeoutSeconds = 60;
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;
  DateTime _lastActivity = DateTime.now();
  Timer? _timer;

  AutoLockService(this.keystore);

  bool get enabled => _enabled;
  bool get locked => _locked;
  int get timeoutSeconds => _timeoutSeconds;
  int get failedAttempts => _failedAttempts;
  bool get lockedOut =>
      _lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!);

  static bool isValidPin(String pin) => RegExp(r'^\d{4,6}$').hasMatch(pin);

  Future<void> init() async {
    _enabled = (await keystore.read(_enabledKey)) == '1';
    _pin = await keystore.read(_pinKey);
    final t = await keystore.read(_timeoutKey);
    if (t != null) _timeoutSeconds = int.tryParse(t) ?? 60;
    if (_enabled && _pin == null) _enabled = false;
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
    notifyListeners();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_enabled || _locked) return;
      if (DateTime.now().difference(_lastActivity).inSeconds >= _timeoutSeconds) {
        _locked = true;
        notifyListeners();
      }
    });
  }

  void recordActivity() {
    if (_locked) return;
    _lastActivity = DateTime.now();
  }

  void lock() {
    if (!_enabled) return;
    _locked = true;
    notifyListeners();
  }

  Future<bool> unlock(String pin) async {
    if (lockedOut) {
      notifyListeners();
      return false;
    }
    if (_pin != null && _pin == pin) {
      _failedAttempts = 0;
      _lockoutUntil = null;
      _locked = false;
      _lastActivity = DateTime.now();
      notifyListeners();
      return true;
    }
    _failedAttempts++;
    if (_failedAttempts >= 5) {
      _lockoutUntil = DateTime.now().add(const Duration(seconds: 30));
    }
    notifyListeners();
    return false;
  }

  Future<bool> enable(String pin, {int timeoutSeconds = 60}) async {
    if (!isValidPin(pin)) return false;
    _pin = pin;
    _enabled = true;
    _timeoutSeconds = timeoutSeconds;
    _lastActivity = DateTime.now();
    await keystore.write(_pinKey, pin);
    await keystore.write(_enabledKey, '1');
    await keystore.write(_timeoutKey, timeoutSeconds.toString());
    notifyListeners();
    return true;
  }

  Future<bool> disable(String pin) async {
    if (_pin != pin) return false;
    _enabled = false;
    _locked = false;
    _pin = null;
    await keystore.delete(_pinKey);
    await keystore.write(_enabledKey, '0');
    notifyListeners();
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_enabled && !_locked) {
        if (DateTime.now().difference(_lastActivity).inSeconds >= _timeoutSeconds) {
          _locked = true;
          notifyListeners();
        } else {
          _lastActivity = DateTime.now();
        }
      }
    }
  }

  void disposeService() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
