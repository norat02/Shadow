# ShadowChat Zero MAX

á»¨ng dá»¥ng nháº¯n tin ngang hÃ ng (P2P) mÃ£ hÃ³a Ä‘áº§u-cuá»‘i, viáº¿t báº±ng Flutter (Android APK, ARM64).

## 1. Cáº¥u trÃºc dá»± Ã¡n

```
shadowchat_zero_max/
â”œâ”€â”€ lib/
â”‚   â”œâ”€â”€ main.dart
â”‚   â”œâ”€â”€ app.dart
â”‚   â”œâ”€â”€ theme.dart
â”‚   â”œâ”€â”€ models/            # Identity, Contact, Message, Conversation, ConversationKey, SignalMessage
â”‚   â”œâ”€â”€ crypto/            # CryptoService (X25519, Ed25519, AES-256-GCM), KeyManager, KeystoreService
â”‚   â”œâ”€â”€ storage/           # DatabaseService (SQLCipher), repositories
â”‚   â”œâ”€â”€ webrtc/            # PeerConnectionManager, IceConfig, SignalingService
â”‚   â”œâ”€â”€ qr/                # QrPairingService
â”‚   â”œâ”€â”€ services/          # Identity, Contact, Chat, Session, Backup
â”‚   â””â”€â”€ ui/screens/        # Splash, Login, ChatList, Chat, QrShow, QrScan, Settings, Keys
â”œâ”€â”€ android/               # Android config, manifest, Kotlin
â”œâ”€â”€ ios/                   # iOS platform scaffolding
â”œâ”€â”€ macos/                 # macOS platform scaffolding
â”œâ”€â”€ linux/                 # Linux platform scaffolding
â”œâ”€â”€ windows/               # Windows platform scaffolding
â”œâ”€â”€ scripts/patch_plugins.sh
â”œâ”€â”€ tools/signaling_server.js
â””â”€â”€ pubspec.yaml
```

## 2. YÃªu cáº§u

- Flutter stable (Ä‘Ã£ thá»­ vá»›i 3.24.5), Dart 3.5.4
- Android SDK 35, build-tools 35.0.0, platform-tools
- JDK 17
- Thiáº¿t bá»‹ má»¥c tiÃªu: Android 15 (POCO F5, ARM64)

## 3. CÃ¡c bÆ°á»›c cÃ i Ä‘áº·t

1. CÃ i Flutter vÃ  Android SDK.
2. Clone/copy dá»± Ã¡n.
3. Cháº¡y `flutter pub get`.
4. Patch plugin: `bash scripts/patch_plugins.sh`.
5. (TÃ¹y chá»n) Cháº¡y signaling server: `node tools/signaling_server.js`.

## 3b. Ná»n táº£ng há»— trá»£

- Android (má»¥c tiÃªu chÃ­nh, APK ARM64).
- iOS, macOS (qua Flutter; cáº§n Xcode).
- Linux, Windows (qua Flutter; SQLite fallback cho desktop, quÃ©t QR háº¡n cháº¿).
- QuÃ©t QR dÃ¹ng mobile_scanner (Android/iOS/macOS/Web). TrÃªn Linux/Windows, mÃ n hÃ¬nh quÃ©t QR hiá»ƒn thá»‹ thÃ´ng bÃ¡o.
- TrÃªn Linux/Windows, lá»‹ch sá»­ DB dÃ¹ng SQLite thÆ°á»ng (khÃ´ng SQLCipher) trong phiÃªn báº£n nÃ y.

## 3c. Táº£i binary dá»±ng sáºµn

Binary dá»±ng sáºµn Ä‘Æ°á»£c cÃ´ng bá»‘ táº¡i GitHub Releases:
https://github.com/norat02/Shadow/releases

- Android: `app-release.apk` (ARM64)
- Windows: `shadowchat_zero_max.exe` (zip)
- macOS: `shadowchat_zero_max.app` (zip)

Build Ä‘Æ°á»£c táº¡o bá»Ÿi GitHub Actions (`.github/workflows/build.yml`).
Báº¡n cÅ©ng cÃ³ thá»ƒ kÃ­ch hoáº¡t build thá»§ cÃ´ng tá»« tab Actions.

## 3d. Táº£i tá»« git

```bash
git clone https://github.com/norat02/Shadow.git
cd Shadow
flutter pub get
bash scripts/patch_plugins.sh
```

## 3e. Táº¡o láº¡i scaffolding ná»n táº£ng (iOS/macOS)

Kho lÆ°u trá»¯ bá» qua cÃ¡c file phá»¥ thuá»™c mÃ´i trÆ°á»ng (Xcode `project.pbxproj`, `Generated.xcconfig`,
`flutter_export_environment.sh`) Ä‘á»ƒ cÃ¢y mÃ£ nguá»“n gá»n vÃ  di Ä‘á»™ng. Sau khi clone, táº¡o láº¡i chÃºng báº±ng:

```bash
flutter create .
flutter pub get
```

Lá»‡nh nÃ y cÆ«šœÈñj[™ÈÚ8n¨È8néHxnæXÈ\ÜÙ]0è[šðì›ˆxn¯ÝH
\XÛÛœÊKˆZ[[^ÕÚ[™ÝÜËÛXXÓÔÂ˜øn©ÛˆÛÛÚZ[ˆ1¬1¨[™È8nê[™È
ÛXZÙKš\ÝX[ÝY[ËÛÙJH°ê›ˆpè^HønéØH¸n¨[‹‚‚˜˜\Ú™›]\ˆZ[\ÈK\™[X\ÙHK]\™Ù]\]›Ü›H[™›ÚYX\›M˜‚’øn¯Ý]xn¨ÎˆZ[Ø\ÛÝ]]ËÙ›]\‹X\ËØ\\™[X\ÙK˜\Ø‚“xnæ]¸n¨ÛˆZ[›Û™ÈpíH±¬8nç[™È°èNˆ\\™[X\ÙK˜\Ø
T“M
HZ[0èšðí™Ë‚‚ˆÈÈKˆðèHTÈ0ê›ˆÐÓÈB‚ŒKˆ¸n«]ðèH1$xn­Ý8nê[™È8né[™ÈÚ0í™È°íH™ÝxnäÛˆønäXÈˆÚÈ°ëš]xn¨Ûˆ0ïHš[HønéØH¸n¨[‹‚Œ‹ˆÛÜH\\™[X\ÙK˜\Ø°èÈ1$ZxnáÛˆøn¨ZK‚ŒËˆÚ8n¨[H°èÈTÈ°èðèH1$xn­Ý‚ˆØxn«\]Y[šØ[Y\˜H°èZXÜ›ÜÛ™HÚH1$q¬8nèØÈ8nãZK‚‚ˆÈÈ‹ˆÚxnàÛH˜Høn¯Ý¸näZHˆÚ]XHZH1$ZxnáÛˆ8n¨ZHÚ0èXÈxn¨[™Â‚ŒKˆ1$ZxnáÛˆøn¨ZHHŒ;"¹ò>ªÒÞªærv’Ôf’óDr¶Œ:2æ†Rà£"âG,:¦âIž¸vâF†þª’¢Þ¹òº–ærNºVærÓâNªòFæ‚L:Öæ‚ÓâÞ¹ò$Ü:2">ºvL;F’"…"6†÷r’à£2âG,:¦âIž¸vâF†þª’#¢Þ¹òº–ærNºVærÓâNªòFæ‚L:Öæ‚Óâ%\:—B""l:\:—BÜ:2>ºvâÆœ:¦âÎª2Ikº62FŒ:¦Ó²¶Œ;6Ž¹–’F†þª’Ikº627W’&Vƒ#SS’à£BâÞ¹ò6†BG,:¦â#²vV%%D2öffW"Ikº62NªòâG&òI¹V’4Eô”4S ¢ÒÎ»6Ž¸Öâ‡FŽºr<;Fær“¢6÷’öffW"öç7vW"V"†þ«v2lH6â.ª6âvžºö<:2F†ž«÷B.¸²à¢ÒÎ»6Ž¸Öâ"‡6–væÆ–ær“¢I«wBU$Â6–væÆ–ær6W'fW"G&öær<:’I«wBº–ærNºVærl:L;–æröÆÆ–ærŒ;&ærà£Râ6Ž¹Ò6†—G.ªærFŒ:’†ž¸6âFŽ¸²%%G.»2Fž«÷"†F—&V7B’†þ«v2%V&VÆ’"à£bâ~ºÖ’F–âæŽªöâlH6â.ª6ã²¶ž¸6ÒG&G.ªærFŒ:’~ºÖ’à£râ¶ž¸6ÒG&6Ž«òI¹’Ü:’&’ò6‡Wž¸6âÞªærI¸2Œ:2Ö–æ‚¾«÷Bî¹’Îª’à ¤ÌkR;Ó¢%G.»2Fž«÷6Ž¸’Ikº62Œ:2æŽªÖâ6R¶†’%D5VW$6öææV7F–öå7FFT6öææV7FVFl8FF6†ææVÂÞ¹òâ&VÆ’Ikº62,:ò<:ò¶†’6æF–FFR”4R¶ž¸7R&VÆ–Ikº62L;–ærâEU$â¶Œ;Fær.ª×BÞ«v2I¸¶æ‚à ¢22râL:Öæ‚ìH6ær.ª6òÞª×@ ¢ÒS$TRn¹¶’U2Ó#SbÔt4Ò6†òNº¶ærŽ¹–’F†þª’à¢ÒFŽ¸öF‡^ªÖâ¶Œ;6ƒ#SS’Â6Žºò¼;ÒFæ‚L:Öæ‚VC#SS’à¢ÒÌkR¶Œ;6.«æræG&ö–B¶W—7F÷&R†fÇWGFW%÷6V7W&U÷7F÷&vR’à¢ÒÎ¸¶6‚>ºÒ5Æ—FRÜ:2Œ;6…5Ä6—†W"’à¢Ò6Ž¹ærŒ:BÎª’V.¹’I«öÒIjâIž¸wRF†VòŽ¹–’F†þª’à¢Ò6Žºò¼;ÒF–âæŽªöâG,:¦â†6öçfW'6F–öä–BÇÂ6÷VçFW"ÇÂ6—†W'FW‡B’à¢Ò¶Œ;Færv†’î¹–’GVærF–âæŽªöâl:òÆörà¢Òî¹–’GVærFŒ;Fær,:ò.¸²ª–â†¶Œ;Fær–×ÆVÖVçBW6‚æ÷F–f–6F–öã²6Ž¸’Æö6Â’à ¢22‚âvž¹¶’ŽªâòL:Öæ‚ìH6ær6Œk†ü:âF†ž¸và ¢ÒF–âæŽªöâF†þª“¢6Œk–×ÆVÖVçBT’l:v†’:&ÒŒI:2.¸ò|;6’VF–òFò¶Œ;FærLkjærFŒ:Ö6‚'V–ÆB’âÖöFVÂŽ¹rG.º2ÖW76vUG—Rçfö–6V6†òLkjærÆ’à¢Ò~ºÖ’f–ÆS¢–×ÆVÖVçBVvV%%D2FF6†ææVÂ…%ÂÜ:2Œ;6U2Ó#SbÔt4ÒÂ6†–æŽ¸ò’â~ºÖ’ª6æ‚÷f–FVònª¶â6Ž¸’¹òÞº–2ÖöFVÂà¢Ò6Ž«òI¹’~ªvâ…v’Ôf’F—&V7Bô&ÇVWFö÷F‚“¢6Œk–×ÆVÖVçBà¢ÒN»¶Œ;6¢6Œk–×ÆVÖVçBà¢ÒŒ:B†ž¸vâ&VÆ’L;–ær¶ž¸6ÒG&6‡^¹v’6æF–FFR”4S²Œ:&âÆþª’Ik¹ÖærI’Þªæ‚Œjâ<;2FŽ¸2>ªvâFŒ:¦Ò¶ž¸6ÒG&à¢Ò7W’&¶Œ;6&6·WL;–ær†6‚77‡&6RIjâvžª6âÂ¶Œ;FærŽª6’$´Dc"ô&vöã"à¢Ò6–væÆ–ær6W'fW"Ì:L;—’6Ž¸Öâl:Žª6’Fòæ|k¹Ö’L;–ær†÷7Bà ¢22’âI:æ‚vœ:.ª6òÞª×@ ¢ÒÜ;BŒ:Ææ‚IRN¸Ö¢6W'fW"†î«÷RL;–ær’6Ž¸’FŽªW’ÖWFFF6–væÆ–ærÂ¶Œ;Fær&òvž¹ÒFŽªW’Æ–çFW‡BF–âæŽªöâ†’¶Œ;6à¢Ò¶Œ;6¶Œ;Fær.¹Ö’¶Ž¸ö’F†ž«÷B.¸³²¶Œ;6&œ:¦ærÌkRG&öær7F÷&vRÜ:2Œ;6&6¶VB.¹ö’æG&ö–B¶W—7F÷&Rà¢Ò6Ž¹ærŒ:BÎª’Nº²6Ž¹’.¹’I«öÒG,;–æröÎ¹¶âÖŒjâÖ†þ«v2Ö.«ærà¢ÒŒ:2Ö–æ‚Fæ‚L:Öæ‚V6Žºò¼;ÒVC#SS’¶†’Æœ:¦âÎª2IªwRFœ:¦â‡Œ:2Ö–æ‚"FŽºr<;Fær’à¢Òvž¹¶’Žªã¢6Œk<;2VF—B6Œ:Öæ‚FŽº–3²–×ÆVÖVçB7'—FòL;–ær<:2&–Ö—F—fRI:2&ž«÷BV|;6’7'—Föw&‡–²¶Žª2ìH6ær6Ž¹ær6–FRÖ6†ææVÂŽºRF‡^¹–2î¸âNª6ærà ¢22â¶ž¸6ÒG&'V–Æ@ ¢ÒfÇWGFW"æÇ—¦V¢6Ž¸’<;&âÆ–çBÞº–2–æfòà¢ÒfÇWGFW"'V–ÆB²Ò×&VÆV6RÒ×F&vWB×ÆFf÷&ÒæG&ö–BÖ&ÓcF¢DŒ8ä‚<9Där†×&VÆV6Ræ²’à¢Ò¶ž¸6ÒG&'VçF–ÖR%vžºö†’Iž¸vâF†þª’FŽª×B4ŒjôIkº62FŽ»2†ž¸vâG&öærÜ;F’G,k¹Öærì:“²Žª6’Fòæ|k¹Ö’L;–ærFŽ»2†ž¸vâF†VòÞºV2bà