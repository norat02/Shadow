# ShadowChat Zero MAX

P2P end-to-end encrypted messenger built with Flutter (Android APK, ARM64).

## 1. Project structure

```
shadowchat_zero_max/
├── lib/
│   ├── main.dart
│   ├── app.dart
│   ├── theme.dart
│   ├── models/            # Identity, Contact, Message, Conversation, ConversationKey, SignalMessage
│   ├── crypto/            # CryptoService (X25519, Ed25519, AES-256-GCM), KeyManager, KeystoreService
│   ├── storage/           # DatabaseService (SQLCipher), repositories
│   ├── webrtc/            # PeerConnectionManager, IceConfig, SignalingService
│   ├── qr/                # QrPairingService
│   ├── services/          # Identity, Contact, Chat, Session, Backup, RustService
│   └── ui/screens/        # Splash, Login, ChatList, Chat, QrShow, QrScan, Settings, Keys
├── rust/                  # Rust native module (flutter_rust_bridge)
├── android/               # Android config, manifest, Kotlin
├── ios/                   # iOS platform scaffolding
├── macos/                 # macOS platform scaffolding
├── linux/                 # Linux platform scaffolding
├── windows/               # Windows platform scaffolding
├── scripts/patch_plugins.sh
├── tools/signaling_server.js
└── pubspec.yaml
```

## 2. Requirements

- Flutter stable (tested with 3.24.5), Dart 3.5.4
- Android SDK 35, build-tools 35.0.0, platform-tools
- JDK 17
- Rust toolchain (rustup) + cargo
- flutter_rust_bridge_codegen (cargo install)
- Target device: Android 15 (POCO F5, ARM64)

## 3. Install steps

1. Install Flutter and Android SDK.
2. Install Rust: `curl https://sh.rustup.rs -sSf | sh`
3. Install codegen: `cargo install flutter_rust_bridge_codegen`
4. Clone/copy project.
5. Run `flutter pub get`.
6. Patch plugins: `bash scripts/patch_plugins.sh`.
7. Generate Rust bindings: `flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.yaml`
8. (Optional) Run signaling server: `node tools/signaling_server.js`.

## 3b. Supported platforms

- Android (primary target, ARM64 APK).
- iOS, macOS (via Flutter; requires Xcode).
- Linux, Windows (via Flutter; desktop SQLite fallback, QR scan limited).
- QR scanning uses mobile_scanner (Android/iOS/macOS/Web). On Linux/Windows, QR scan screen shows a notice.
- On Linux/Windows, history DB uses plain SQLite (no SQLCipher) in this version.

## 3c. Download pre-built binaries

Pre-built binaries are published as GitHub Releases:
https://github.com/norat02/Shadow/releases

- Android: `app-release.apk` (ARM64)
- Windows: `shadowchat_zero_max.exe` (zip)
- macOS: `shadowchat_zero_max.app` (zip)

Builds are produced by GitHub Actions (`.github/workflows/build.yml`).
You can also trigger a build manually from the Actions tab.

## 3d. Download from git

```bash
git clone https://github.com/norat02/Shadow.git
cd Shadow
flutter pub get
bash scripts/patch_plugins.sh
flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.yaml
```

## 3e. Regenerate platform scaffolding (iOS/macOS)

The repository omits environment-specific files (Xcode `project.pbxproj`, `Generated.xcconfig`,
`flutter_export_environment.sh`) so the tree stays portable. After cloning, regenerate them with:

```bash
flutter create .
flutter pub get
```

This also restores any missing binary image assets (app icons). Linux/Windows/macOS builds
require the matching toolchain (cmake, Visual Studio, Xcode) on your machine.

## 4. Build APK (Release, ARM64)

```bash
flutter build apk --release --target-platform android-arm64
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

A build produced in this environment: `app-release.apk` (ARM64) built successfully.

## 5. Install APK on POCO F5

1. Enable "Install unknown apps" for your file manager.
2. Copy `app-release.apk` to the phone.
3. Tap the APK and install.
4. Grant Camera and Microphone permissions when prompted.

## 6. P2P connection test between two phones on different networks

1. Phone A and Phone B on different Wi-Fi/4G networks.
2. On Phone A: open app -> create identity -> open "Mã QR của tôi" (QR show).
3. On Phone B: open app -> create identity -> "Quét QR" and scan Phone A's code. Contact added; conversation key derived via X25519.
4. Open the chat on Phone B; WebRTC offer is created. Exchange SDP/ICE:
   - Option A (manual): copy the offer/answer via QR or text between devices.
   - Option B (signaling): set signaling server URL in app settings and use room polling.
5. Wait for status chip to show "P2P trực tiếp" (direct) or "Qua relay".
6. Send text messages; verify delivery states.
7. Test airplane-mode / network switch to verify reconnect.

Note: Direct P2P is only claimed after `RTCPeerConnectionStateConnected` AND data channel open. Relay is reported when an ICE candidate of type `relay` is used. TURN is not enabled by default.

## 7. Security features

- E2EE with AES-256-GCM per conversation.
- X25519 key agreement, Ed25519 identity signatures.
- Android Keystore-backed key storage (flutter_secure_storage).
- Encrypted SQLite history (SQLCipher).
- Replay protection via per-conversation monotonic counter.
- Message signatures over (conversationId || counter || ciphertext).
- No message content in logs.
- Notification content hidden (not implemented as push notifications; local only).

## 8. Known limitations / incomplete features

- Voice messages: UI and recording not implemented (audio packages removed due to build incompatibility). Model supports `MessageType.voice` for future use.
- Image/video/file sending: model supports attachments, but file picker wiring is minimal; end-to-end file chunking over data channel not implemented.
- Nearby mode (Wi-Fi Direct/Bluetooth): not implemented.
- Auto-lock: not implemented.
- Relay detection uses ICE candidate string inspection; robust path classification may need additional checks.
- Backup key derivation uses a simple passphrase hash, not PBKDF2/Argon2.
- Signaling server is optional and must be hosted by the user.
- Rust native module: only hash/encode helpers are implemented so far; crypto (AES/X25519/Ed25519) and WebRTC optimizations are planned.

## 9. Security assessment

- Threat model: server (if used) only sees signaling metadata, never message plaintext or keys.
- Keys never leave the device; private keys stored in Android Keystore-backed encrypted storage.
- Replay protection rejects duplicate/higher-or-equal counters.
- Identity verification via Ed25519 signature on first contact (manual QR verification).
- Limitations: no formal audit; crypto implementation uses well-known primitives via `cryptography` package; side-channel resistance depends on platform.

## 10. Build verification

- `flutter analyze`: only info-level lints remain.
- `flutter build apk --release --target-platform android-arm64`: SUCCESS (app-release.apk).
- Runtime P2P test between two physical phones was NOT performed in this environment; must be executed by the user per section 6.
