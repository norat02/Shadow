import 'dart:typed_data';

import '../api.dart' as rust_api;

/// Thin wrapper around the Rust native module (hash/encode helpers).
class RustService {
  Future<String> sha256Hex(Uint8List input) =>
      rust_api.sha256Hex(input: input.toList());

  Future<String> base64Encode(Uint8List input) =>
      rust_api.base64Encode(input: input.toList());

  Future<Uint8List> base64Decode(String input) async =>
      Uint8List.fromList(await rust_api.base64Decode(input: input));

  Future<Uint8List> xorBytes(Uint8List a, Uint8List b) async =>
      Uint8List.fromList(await rust_api.xorBytes(a: a.toList(), b: b.toList()));
}
