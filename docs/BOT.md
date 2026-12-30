# Huong dan tao Bot cho ShadowChat Zero MAX

ShadowChat khong co may chu trung tam. Bot cung la mot **peer P2P** nhu moi nguoi dung khac: no co danh tinh (khoa X25519 + Ed25519), trao doi khoa hoi thoai qua X25519, va gui/nhan tin nhan ma hoa AES-256-GCM qua WebRTC DataChannel.

Huong dan nay cho ban tu tao bot theo y minh, tu host va tu code, giong Telegram Bot nhung chay ngang hang.

## 1. Khai niem "Bot token"

Trong ShadowChat, "token" cua bot la **goi danh tinh** (identity bundle) chua khoa cong khai cua bot:

```json
{
  "id": "<uuid cua bot>",
  "name": "MyBot",
  "ed25519PublicKey": "<base64>",
  "x25519PublicKey": "<base64>"
}
```

Ban tao goi nay bang script `tools/bot_example/gen_token.py` (xem muc 4). Sau do:

1. Nguoi dung import goi danh tinh cua bot vao app (them lien lac) — tuong duong "tao bot" trong Telegram.
2. Bot import danh tinh cua nguoi dung (hoac quet QR) — de hai ben tinh ra cung khoa hoi thoai (X25519).
3. Hai ben trao doi SDP/ICE (bundle) de mo kenh WebRTC.
4. Bot gui/nhan tin nhan ma hoa.

Khong co "BotFather" trung tam: token do chinh ban tao va phan phoi.

## 2. Tao danh tinh bot (token)

Chay script:

```bash
cd tools/bot_example
python3 gen_token.py --name "MyBot" --out bot_token.json
```

Ket qua `bot_token.json` chua khoa rieng (giu bi mat) va khoa cong khai (phan phoi). File `bot_token.json` **khong duoc commit**.

## 3. Them bot vao app (phia nguoi dung)

1. Nguoi dung mo app -> "Quet QR" va quet ma QR do bot hien thi (ma QR chua identity bundle cua bot).
2. Hoac nguoi dung dan identity bundle (khoa cong khai) cua bot vao app (neu app ho tro nhap tay).
3. App tinh khoa hoi thoai tu X25519 (shared secret -> HKDF-SHA256).
4. Trao doi SDP/ICE de mo kenh P2P (xem muc 5).

Bot cung can danh tinh cua nguoi dung de tinh cung khoa. Cach don gian nhat: bot hien thi QR cua minh; nguoi dung quet; sau do app hien thi bundle SDP; nguoi dung copy bundle do va dan vao bot (hoac nguoc lai). Quy trinh giong muc 6 cua README.

## 4. Cac file vi du

- `tools/bot_example/gen_token.py` — tao danh tinh bot.
- `tools/bot_example/bot.py` — bot mau (echo) dung Python, minh hoa crypto va framing.
- `tools/bot_example/requirements.txt` — thu vien can cai.

## 5. Trao doi SDP/ICE (signaling thu cong)

ShadowChat khong bat buoc signaling server. De bot va app ket noi:

1. Bot tao offer -> in ra "local bundle" (base64 cua JSON `{sdp, type, candidates}`).
2. Nguoi dung dan bundle cua bot vao app (hoac quet QR).
3. App tao answer -> in ra bundle.
4. Nguoi dung dan bundle cua app vao bot (stdin).
5. Ca hai ap dung bundle cua ben kia -> kenh WebRTC mo.

Bot mau `bot.py` dung stdin/stdout de lam viec nay.

## 6. Dinh dang wire message

Moi tin nhan di qua DataChannel la JSON UTF-8. Hai loai:

### 6.1 Tin nhan van ban

```json
{
  "v": 1,
  "id": "<uuid tin nhan>",
  "conv": "<conversationId>",
  "from": "<id nguoi gui>",
  "to": "<id nguoi nhan hoac groupId>",
  "type": "text",
  "ts": 1700000000000,
  "counter": 1,
  "c": "<cipherText base64>",
  "n": "<nonce base64 (12 byte)>",
  "m": "<mac base64 (16 byte)>",
  "sig": "<chu ky Ed25519 base64>"
}
```

- `cipherText` = AES-256-GCM(plaintext) voi khoa hoi thoai.
- `sig` = Ed25519_sign(senderPriv, UTF8(conv|counter|c)).
- Ben nhan kiem tra replay (counter), giai ma, xac minh chu ky.

### 6.2 File

Bat dau bang `file_start`, sau do nhieu `file_chunk`:

```json
{"kind":"file_start","id":"...","conv":"...","from":"...","to":"...","name":"a.png","size":1234,"total":2,"n":"...","m":"..."}
{"kind":"file_chunk","id":"...","idx":0,"data":"<base64 chunk cua cipherText>"}
{"kind":"file_chunk","id":"...","idx":1,"data":"..."}
```

Ben nhan ghep cac chunk theo `idx`, giai ma AES-GCM ra bytes, luu file.

### 6.3 ConversationId

- Chat 1-1: `conv_<contactId>` (khuyen nghi: `conv_<id bot>` khi nguoi dung chat voi bot, va bot dung cung gia tri).
- Chat nhom: `group_<groupId>`.

## 7. Crypto chi tiet

| Muc dich | Thuat toan |
|---|---|
| Danh tinh | Ed25519 (ky), X25519 (trao doi khoa) |
| Tin nhan | AES-256-GCM |
| Suy ra khoa hoi thoai | X25519 shared secret -> HKDF-SHA256 (salt rong, info = conversationId, output 32 byte) |
| Chu ky tin nhan | Ed25519 over UTF8(`{conv}|{counter}|{c}`) |
| Chong phat lai | counter tang dan theo hoi thoai |

HKDF dung `Hkdf(hmac: Hmac.sha256(), outputLength: 32)` voi salt rong va info = conversationId (UTF-8). Khop voi goi `cryptography` cua Dart.

## 8. Vi du bot echo (Python)

Xem `tools/bot_example/bot.py`. Bot mau:

1. Tai danh tinh tu `bot_token.json`.
2. In local bundle (sau khi nguoi dung dan remote bundle).
3. Nhan tin nhan, giai ma, in ra, gui lai "Echo: ...".

Bot mau dung manual bundle exchange qua stdin/stdout. De chay:

```bash
pip install -r requirements.txt
python3 bot.py --token bot_token.json
```

Kiem tra crypto: `python3 bot.py --demo`.

## 9. Tu host bot

- Bot la mot process chay lien tuc (server cua ban). No giu khoa rieng trong file an toan.
- Co the chay tren VPS, Raspberry Pi, may ca nhan.
- Vi P2P, bot can ket noi mang ra internet (hoac cung LAN voi nguoi dung) de WebRTC hoat dong. Neu sau NAT, co the can TURN server (tu host coturn).
- Bot co the phuc vu nhieu nguoi dung: moi nguoi dung la mot peer rieng; bot giu danh sach peer va khoa hoi thoai cho tung nguoi.

## 10. Han che hien tai

- App chua co HTTP API/Webhook nhu Telegram; bot phai implement giao thuc P2P (WebRTC + crypto) nhu tren.
- Chua co "BotFather": ban tu tao va phan phoi token.
- Nhom: bot co the tham gia nhom nhu thanh vien (mesh), nhung phai tu quan ly ket noi voi tung thanh vien.
- Chua co push notification; bot phai chu dong poll/duy tri ket noi.

## 11. Goi y mo rong

- Viet bot bang Node.js/Go/Rust dung `libsodium` + `node-webrtc`/`webrtc-rs`.
- Them webhook: bot nhan tin nhan qua DataChannel va goi HTTP webhook cua ban.
- Them lenh `/start`, `/help` nhu Telegram bang cach parse text o phia bot.
- Luu conversation key va peer list vao DB cua bot de khoi phuc sau restart.
