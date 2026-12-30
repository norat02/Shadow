# ShadowChat Zero MAX

Ứng dụng nhắn tin ngang hàng (P2P) mã hóa đầu-cuối, viết bằng Flutter (Android APK, ARM64).

## 1. Cấu trúc dự án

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
│   ├── services/          # Identity, Contact, Chat, Session, Backup
│   └── ui/screens/        # Splash, Login, ChatList, Chat, QrShow, QrScan, Settings, Keys
├── android/               # Android config, manifest, Kotlin
├── ios/                   # iOS platform scaffolding
├── macos/                 # macOS platform scaffolding
├── linux/                 # Linux platform scaffolding
├── windows/               # Windows platform scaffolding
├── scripts/patch_plugins.sh
├── tools/signaling_server.js
└── pubspec.yaml
```

## 2. Yêu cầu

- Flutter stable (đã thử với 3.24.5), Dart 3.5.4
- Android SDK 35, build-tools 35.0.0, platform-tools
- JDK 17
- Thiết bị mục tiêu: Android 15 (POCO F5, ARM64)

## 3. Các bước cài đặt

1. Cài Flutter và Android SDK.
2. Clone/copy dự án.
3. Chạy `flutter pub get`.
4. Patch plugin: `bash scripts/patch_plugins.sh`.
5. (Tùy chọn) Chạy signaling server: `node tools/signaling_server.js`.

## 3b. Nền tảng hỗ trợ

- Android (mục tiêu chính, APK ARM64).
- iOS, macOS (qua Flutter; cần Xcode).
- Linux, Windows (qua Flutter; SQLite fallback cho desktop, quét QR hạn chế).
- Quét QR dùng mobile_scanner (Android/iOS/macOS/Web). Trên Linux/Windows, màn hình quét QR hiển thị thông báo.
- Trên Linux/Windows, lịch sử DB dùng SQLite thường (không SQLCipher) trong phiên bản này.

## 3c. Tải app cho từng nền tảng

Workflow `.github/workflows/build.yml` tạo artifact cho Android, Windows, macOS, Linux, iOS. Kích hoạt thủ công: tab Actions -> "Build and Release" -> Run workflow.

Bản phát hành: https://github.com/norat02/Shadow/releases

Lưu ý: bản release hiện có thể chưa có file đính kèm. Khi đó dùng artifact trong tab Actions hoặc tự build từ mã nguồn.

### Android (điện thoại/tablet)

- Tải artifact `shadowchat-android-apk` trong tab Actions (file `app-release.apk`, ARM64), hoặc file APK trong Releases.
- Hoặc build: `flutter build apk --release --target-platform android-arm64`.
- Cài đặt: copy APK vào máy -> mở file -> cho phép "Cài đặt ứng dụng không rõ nguồn gốc" -> Install.

### iPhone / iPad (iOS)

- Tải artifact `shadowchat-ios` trong tab Actions (file `Runner.app`, chưa ký). Artifact này chỉ dùng để build/ký tiếp bằng Xcode; không cài trực tiếp lên máy.
- CI build Rust cho iOS (`aarch64-apple-ios`) và đóng gói thư viện thành `shadowchat_rust.framework` trong `Runner.app/Frameworks` để `RustLib` chạy được.
- Hoặc build trên Mac: `flutter pub get`, `cd ios && pod install`, `cd rust && rustup target add aarch64-apple-ios && cargo build --release --target aarch64-apple-ios`, rồi `flutter build ios --release --no-codesign` và copy thư viện vào `Runner.app/Frameworks` như CI.
- Mở `ios/Runner.xcworkspace` bằng Xcode, chọn Team ký (Apple ID/Developer), chọn thiết bị iPhone/iPad rồi Run.
- Cài lên iPhone/iPad thật cần tài khoản Apple Developer (hoặc dùng TestFlight để chia sẻ).

### MacBook (macOS)

- Tải artifact `shadowchat-macos` trong tab Actions, hoặc file trong Releases.
- Hoặc build trên Mac: `flutter build macos --release`.
- Mở file `.app`. Nếu macOS chặn: chuột phải -> Open. Có thể cần cấp quyền Camera/Micro.

### Windows

- Tải artifact `shadowchat-windows` trong tab Actions (thư mục `Release` chứa file `.exe`), hoặc file trong Releases.
- Hoặc build trên Windows: `flutter build windows --release`.
- Chạy file `shadowchat_zero_max.exe`.

### Linux

- Tải artifact `shadowchat-linux` trong tab Actions (thư mục `bundle`), hoặc file trong Releases.
- Hoặc build trên Linux: cài `clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev`, rồi `flutter build linux --release`.
- Chạy file trong `bundle/` (cần GTK 3).

## 3d. Tải từ git

```bash
git clone https://github.com/norat02/Shadow.git
cd Shadow
flutter pub get
bash scripts/patch_plugins.sh
```

## 3e. Tạo lại scaffolding nền tảng (iOS/macOS)

Kho lưu trữ bỏ qua các file phụ thuộc môi trường (Xcode `project.pbxproj`, `Generated.xcconfig`,
`flutter_export_environment.sh`) để cây mã nguồn gọn và di động. Sau khi clone, tạo lại chúng bằng:

```bash
flutter create .
flutter pub get
```

Lệnh này cũng khôi phục các asset ảnh còn thiếu (app icons). Build Linux/Windows/macOS
cần toolchain tương ứng (cmake, Visual Studio, Xcode) trên máy của bạn.

```bash
flutter build apk --release --target-platform android-arm64
```

Kết quả: `build/app/outputs/flutter-apk/app-release.apk`

Một bản build trong môi trường này: `app-release.apk` (ARM64) build thành công.

## 5. Cài APK lên POCO F5

1. Bật "Cài đặt ứng dụng không rõ nguồn gốc" cho trình quản lý file của bạn.
2. Copy `app-release.apk` vào điện thoại.
3. Chạm vào APK và cài đặt.
4. Cấp quyền Camera và Microphone khi được hỏi.

## 6. Kiểm tra kết nối P2P giữa hai điện thoại khác mạng

1. Điện thoại A và B ở các mạng Wi-Fi/4G khác nhau.
2. Trên điện thoại A: mở ứng dụng -> tạo danh tính -> mở "Mã QR của tôi" (QR show).
3. Trên điện thoại B: mở ứng dụng -> tạo danh tính -> "Quét QR" và quét mã của A. Liên lạc được thêm; khóa hội thoại được suy ra qua X25519.
4. Mở chat trên B; WebRTC offer được tạo. Trao đổi SDP/ICE:
   - Lựa chọn A (thủ công): copy offer/answer qua QR hoặc văn bản giữa các thiết bị.
   - Lựa chọn B (signaling): đặt URL signaling server trong cài đặt ứng dụng và dùng polling phòng.
5. Chờ chip trạng thái hiển thị "P2P trực tiếp" (direct) hoặc "Qua relay".
6. Gửi tin nhắn văn bản; kiểm tra trạng thái gửi.
7. Kiểm tra chế độ máy bay / chuyển mạng để xác minh kết nối lại.

Lưu ý: P2P trực tiếp chỉ được xác nhận sau khi `RTCPeerConnectionStateConnected` VÀ data channel mở. Relay được báo cáo khi candidate ICE kiểu `relay` được dùng. TURN không bật mặc định.

## 7. Tính năng bảo mật

- E2EE với AES-256-GCM cho từng hội thoại.
- Thỏa thuận khóa X25519, chữ ký danh tính Ed25519.
- Lưu khóa bằng Android Keystore (flutter_secure_storage).
- Lịch sử SQLite mã hóa (SQLCipher).
- Chống phát lại qua bộ đếm đơn điệu theo hội thoại.
- Chữ ký tin nhắn trên (conversationId || counter || ciphertext).
- Không ghi nội dung tin nhắn vào log.
- Nội dung thông báo bị ẩn (không implement push notification; chỉ local).

## 7b. Nhóm và phân phối khóa nhóm

- Người tạo nhóm (owner) tạo khóa AES-256 của nhóm `group_<groupId>`.
- Khi một thành viên kết nối P2P với owner (mesh), owner gửi khóa nhóm cho thành viên đó qua tin nhắn điều khiển `group_key`. Khóa nhóm được mã hóa bằng khóa bọc (wrap key) suy ra từ X25519 giữa owner và thành viên (HKDF info = `group_key|<groupId>`), kèm chữ ký Ed25519 của owner.
- Thành viên xác minh chữ ký, giải mã và lưu khóa nhóm, rồi giải mã được tin nhắn/file nhóm.
- Bộ đếm chống phát lại tính theo từng người gửi (conversationId + senderId) để nhiều thành viên gửi cùng lúc không đè nhau.
- Thành viên chưa nhận khóa nhóm sẽ chưa gửi/đọc được tin nhắn nhóm cho tới khi kết nối với owner.

## 7c. Mã số mã hóa

- Mỗi cuộc trò chuyện có màn hình "Mã số mã hóa" (nút hình vân tay ở thanh trên cùng của chat riêng và chat nhóm).
- App tự tạo ngẫu nhiên khóa AES-256 cho hội thoại nếu chưa có, rồi hiển thị dạng ảnh ô vuông và chuỗi hex.
- Chat nhóm: chỉ chủ nhóm (owner) xem được mã số mã hóa. Thành viên khác thấy thông báo "Chỉ chủ nhóm mới xem được".
- Khi mở màn hình này, app bật cờ chống chụp màn hình/quay màn hình (Android FLAG_SECURE). Cờ được tắt khi rời màn hình.
- Cài đặt -> "Chặn chụp màn hình": bật để chặn chụp/quay màn hình cho toàn bộ ứng dụng (lưu lại sau khi khởi động lại). Chỉ áp dụng trên Android.

## 8. Giới hạn / tính năng chưa hoàn thiện

- Tin nhắn thoại: chưa implement UI và ghi âm (đã bỏ gói audio do không tương thích build). Model hỗ trợ `MessageType.voice` cho tương lai.
- Gửi file: implement qua WebRTC data channel (P2P, mã hóa AES-256-GCM, chia nhỏ). Gửi ảnh/video vẫn chỉ ở mức model.
- Chế độ gần (Wi-Fi Direct/Bluetooth): chưa implement.
- Tự khóa: chưa implement.
- Phát hiện relay dùng kiểm tra chuỗi candidate ICE; phân loại đường đi mạnh hơn có thể cần thêm kiểm tra.
- Suy ra khóa backup dùng hash passphrase đơn giản, không phải PBKDF2/Argon2.
- Signaling server là tùy chọn và phải do người dùng host.

## 9. Đánh giá bảo mật

- Mô hình đe dọa: server (nếu dùng) chỉ thấy metadata signaling, không bao giờ thấy plaintext tin nhắn hay khóa.
- Khóa không rời khỏi thiết bị; khóa riêng lưu trong storage mã hóa backed bởi Android Keystore.
- Chống phát lại từ chối bộ đếm trùng/lớn-hơn-hoặc-bằng.
- Xác minh danh tính qua chữ ký Ed25519 khi liên lạc đầu tiên (xác minh QR thủ công).
- Giới hạn: chưa có audit chính thức; implement crypto dùng các primitive đã biết qua gói `cryptography`; khả năng chống side-channel phụ thuộc nền tảng.

## 10b. Tạo bot (tự host, tự code)

ShadowChat không có máy chủ trung tâm, nên bot cũng là một peer P2P. Xem hướng dẫn chi tiết tại `docs/BOT.md`.

Tóm tắt:

1. Tạo danh tính bot: `cd tools/bot_example && python3 gen_token.py --name "MyBot" --out bot_token.json`.
2. Phân phối khóa công khai của bot cho người dùng (QR hoặc text).
3. Người dùng thêm bot qua Cài đặt -> "Bot / API token" (dán token, đổi token, hoặc tạo bot mới); hoặc quét QR. Hai bên trao đổi SDP/ICE để mở kênh WebRTC.
4. Bot gửi/nhận tin nhắn mã hóa AES-256-GCM; có thể tự thêm lệnh (/start, /help, ...) ở phía bot.

Ví dụ kiểm tra crypto: `python3 bot.py --demo`.

## 10. Kiểm tra build

- `flutter analyze`: chỉ còn lint mức info.
- `flutter build apk --release --target-platform android-arm64`: THÀNH CÔNG (app-release.apk).
- Kiểm tra runtime P2P giữa hai điện thoại thật CHƯA được thực hiện trong môi trường này; phải do người dùng thực hiện theo mục 6.
