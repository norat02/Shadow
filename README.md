# ShadowChat Zero MAX

Ung dung nhan tin ngang hang (P2P) ma hoa dau-cuoi, viet bang Flutter (Android APK, ARM64).

## 1. Cau truc du an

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

## 2. Yeu cau

- Flutter stable (da thu voi 3.24.5), Dart 3.5.4
- Android SDK 35, build-tools 35.0.0, platform-tools
- JDK 17
- Thiet bi muc tieu: Android 15 (POCO F5, ARM64)

## 3. Cac buoc cai dat

1. Cai Flutter va Android SDK.
2. Clone/copy du an.
3. Chay `flutter pub get`.
4. Patch plugin: `bash scripts/patch_plugins.sh`.
5. (Tuy chon) Chay signaling server: `node tools/signaling_server.js`.

## 3b. Nen tang ho tro

- Android (muc tieu chinh, APK ARM64).
- iOS, macOS (qua Flutter; can Xcode).
- Linux, Windows (qua Flutter; SQLite fallback cho desktop, quet QR han che).
- Quet QR dung mobile_scanner (Android/iOS/macOS/Web). Tren Linux/Windows, man hinh quet QR hien thi thong bao.
- Tren Linux/Windows, lich su DB dung SQLite thuong (khong SQLCipher) trong phien ban nay.

## 3c. Tai binary dung san

Binary dung san duoc cong bo tai GitHub Releases:
https://github.com/norat02/Shadow/releases

- Android: `app-release.apk` (ARM64)
- Windows: `shadowchat_zero_max.exe` (zip)
- macOS: `shadowchat_zero_max.app` (zip)

Build duoc tao boi GitHub Actions (`.github/workflows/build.yml`).
Ban cung co the kich hoat build thu cong tu tab Actions.

## 3d. Tai tu git

```bash
git clone https://github.com/norat02/Shadow.git
cd Shadow
flutter pub get
bash scripts/patch_plugins.sh
```

## 3e. Tao lai scaffolding nen tang (iOS/macOS)

Kho luu tru bo qua cac file phu thuoc moi truong (Xcode `project.pbxproj`, `Generated.xcconfig`,
`flutter_export_environment.sh`) de cay ma nguon gon va di dong. Sau khi clone, tao lai chung bang:

```bash
flutter create .
flutter pub get
```

Lenh nay cung khoi phuc cac asset anh con thieu (app icons). Build Linux/Windows/macOS
can toolchain tuong ung (cmake, Visual Studio, Xcode) tren may cua ban.

```bash
flutter build apk --release --target-platform android-arm64
```

Ket qua: `build/app/outputs/flutter-apk/app-release.apk`

Mot ban build trong moi truong nay: `app-release.apk` (ARM64) build thanh cong.

## 5. Cai APK len POCO F5

1. Bat "Cai dat ung dung khong ro nguon goc" cho trinh quan ly file cua ban.
2. Copy `app-release.apk` vao dien thoai.
3. Cham vao APK va cai dat.
4. Cap quyen Camera va Microphone khi duoc hoi.

## 6. Kiem tra ket noi P2P giua hai dien thoai khac mang

1. Dien thoai A va B o cac mang Wi-Fi/4G khac nhau.
2. Tren dien thoai A: mo ung dung -> tao danh tinh -> mo "Ma QR cua toi" (QR show).
3. Tren dien thoai B: mo ung dung -> tao danh tinh -> "Quet QR" va quet ma cua A. Lien lac duoc them; khoa hoi thoai duoc suy ra qua X25519.
4. Mo chat tren B; WebRTC offer duoc tao. Trao doi SDP/ICE:
   - Lua chon A (thu cong): copy offer/answer qua QR hoac van ban giua cac thiet bi.
   - Lua chon B (signaling): dat URL signaling server trong cai dat ung dung va dung polling phong.
5. Cho chip trang thai hien thi "P2P truc tiep" (direct) hoac "Qua relay".
6. Gui tin nhan van ban; kiem tra trang thai gui.
7. Kiem tra che do may bay / chuyen mang de xac minh ket noi lai.

Luu y: P2P truc tiep chi duoc xac nhan sau khi `RTCPeerConnectionStateConnected` VA data channel mo. Relay duoc bao cao khi candidate ICE kieu `relay` duoc dung. TURN khong bat mac dinh.

## 7. Tinh nang bao mat

- E2EE voi AES-256-GCM cho tung hoi thoai.
- Thoa thuan khoa X25519, chu ky danh tinh Ed25519.
- Luu khoa bang Android Keystore (flutter_secure_storage).
- Lich su SQLite ma hoa (SQLCipher).
- Chong phat lai qua bo dem don dieu theo hoi thoai.
- Chu ky tin nhan tren (conversationId || counter || ciphertext).
- Khong ghi noi dung tin nhan vao log.
- Noi dung thong bao bi an (khong implement push notification; chi local).

## 8. Gioi han / tinh nang chua hoan thien

- Tin nhan thoai: chua implement UI va ghi am (da bo goi audio do khong tuong thich build). Model ho tro `MessageType.voice` cho tuong lai.
- Gui file: implement qua WebRTC data channel (P2P, ma hoa AES-256-GCM, chia nho). Gui anh/video van chi o muc model.
- Che do gan (Wi-Fi Direct/Bluetooth): chua implement.
- Tu khoa: chua implement.
- Phat hien relay dung kiem tra chuoi candidate ICE; phan loai duong di manh hon co the can them kiem tra.
- Suy ra khoa backup dung hash passphrase don gian, khong phai PBKDF2/Argon2.
- Signaling server la tuy chon va phai do nguoi dung host.

## 9. Danh gia bao mat

- Mo hinh de doa: server (neu dung) chi thay metadata signaling, khong bao gio thay plaintext tin nhan hay khoa.
- Khoa khong roi khoi thiet bi; khoa rieng luu trong storage ma hoa backed boi Android Keystore.
- Chong phat lai tu choi bo dem trung/lon-hon-hoac-bang.
- Xac minh danh tinh qua chu ky Ed25519 khi lien lac dau tien (xac minh QR thu cong).
- Gioi han: chua co audit chinh thuc; implement crypto dung cac primitive da biet qua goi `cryptography`; kha nang chong side-channel phu thuoc nen tang.

## 10b. Tao bot (tu host, tu code)

ShadowChat khong co may chu trung tam, nen bot cung la mot peer P2P. Xem huong dan chi tiet tai `docs/BOT.md`.

Tom tat:

1. Tao danh tinh bot: `cd tools/bot_example && python3 gen_token.py --name "MyBot" --out bot_token.json`.
2. Phan phoi khoa cong khai cua bot cho nguoi dung (QR hoac text).
3. Nguoi dung them bot nhu lien lac; hai ben trao doi SDP/ICE de mo kenh WebRTC.
4. Bot gui/nhan tin nhan ma hoa AES-256-GCM; co the tu them lenh (/start, /help, ...) o phia bot.

Vi du kiem tra crypto: `python3 bot.py --demo`.

## 10. Kiem tra build

- `flutter analyze`: chi con lint muc info.
- `flutter build apk --release --target-platform android-arm64`: THANH CONG (app-release.apk).
- Kiem tra runtime P2P giua hai dien thoai that CHUA duoc thuc hien trong moi truong nay; phai do nguoi dung thuc hien theo muc 6.
