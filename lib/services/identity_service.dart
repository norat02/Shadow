import '../crypto/key_manager.dart';
import '../models/identity.dart';

class IdentityService {
  final KeyManager keys;
  IdentityService(this.keys);

  Future<Identity> create(String name) => keys.createIdentity(name);
  Future<Identity?> load() => keys.loadIdentity();
  Future<bool> has() => keys.hasIdentity();
  Future<void> wipe() => keys.wipeIdentity();
}
