import 'dart:convert';

import '../models/contact.dart';
import '../models/identity.dart';
import '../models/signaling.dart';

class QrPairingService {
  String encodeIdentity(Identity self) {
    return base64Encode(utf8.encode(jsonEncode({
      't': 'id',
      'id': self.id,
      'name': self.displayName,
      'ed': self.ed25519PublicKey,
      'x': self.x25519PublicKey,
    })));
  }

  Contact? decodeIdentity(String payload) {
    try {
      final m = jsonDecode(utf8.decode(base64Decode(payload))) as Map<String, dynamic>;
      if (m['t'] != 'id') return null;
      return Contact(
        id: m['id'] as String,
        displayName: m['name'] as String,
        ed25519PublicKey: m['ed'] as String,
        x25519PublicKey: m['x'] as String,
        addedAt: DateTime.now(),
        verified: false,
      );
    } catch (_) {
      return null;
    }
  }

  String encodeSignal(SignalMessage msg) {
    return base64Encode(utf8.encode(jsonEncode(msg.toJson())));
  }

  SignalMessage? decodeSignal(String payload) {
    try {
      final m = jsonDecode(utf8.decode(base64Decode(payload))) as Map<String, dynamic>;
      return SignalMessage.fromJson(m);
    } catch (_) {
      return null;
    }
  }
}
