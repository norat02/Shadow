# Hướng dẫn tạo Bot cho ShadowChat Zero MAX

ShadowChat không có máy chủ trung tâm. Bot cũng là một **peer P2P** như mọi người dùng khác: nó có danh tính (khóa X25519 + Ed25519), trao đổi khóa hội thoại qua X25519, và gửi/nhận tin nhắn mã hóa AES-256-GCM qua WebRTC DataChannel.

Hướng dẫn này cho bạn tự tạo bot theo ý mình, tự host và tự code, giống Telegram Bot nhưng chạy ngang hàng.

## 1. Khái niệm "Bot token"

Trong ShadowChat, "token" của bot là **gói danh tính** (identity bundle) chứa khóa công khai của bot:

```json
{
  "id": "<uuid của bot>",
  "name": "MyBot",
  "ed25519PublicKey": "<base64>",
  "x25519PublicKey": "<base64>"
}
```

Bạn tạo gói này bằng script `tools/bot_example/gen_token.py` (xem mục 4). Sau đó:

1. Người dùng import gói danh tính của bot vào app (thêm liên lạc) — tương đương "tạo bot" trong Telegram.
2. Bot import danh tính của người dùng (hoặc quét QR) — để hai bên tính ra cùng khóa hội thoại (X25519).
3. Hai bên trao đổi SDP/ICE (bundle) để mở kênh WebRTC.
4. Bot gửi/nhận tin nhắn mã hóa.

Không có "BotFather" trung tâm: token do chính bạn tạo và phân phối.

## 2. Tạo danh tính bot (token)

Chạy script:

```bash
cd tools/bot_example
python3 gen_token.py --name "MyBot" --out bot_token.json
```

Kết quả `bot_token.json` chứa khóa riêng (giữ bí mật) và khóa công khai (phân phối). File `bot_token.json` **không được commit** (đã có trong .gitignore mẫu).

## 3. Thêm bot vào app (phía người dùng)

Có hai cách thêm bot vào app.

**Cách A — qua Cài đặt (khuyến nghị):**

1. Người dùng mở app -> Cài đặt -> "Bot / API token".
2. Dán bot token (JSON đầy đủ từ `gen_token.py`, hoặc identity bundle công khai) rồi nhấn "Lưu token".
3. Hoặc nhấn "Tạo bot mới", nhập tên bot. App tạo token mới (gồm cả khóa riêng) và thêm bot làm liên lạc; người dùng copy token để chạy bot.
4. Đổi token: dán token khác rồi nhấn "Lưu token". Liên lạc bot và khóa hội thoại được cập nhật theo token mới.
5. App tính khóa hội thoại từ X25519 (shared secret -> HKDF-SHA256).
6. Trao đổi SDP/ICE để mở kênh P2P (xem mục 5).

**Cách B — quét QR:**

1. Người dùng mở app -> "Quét QR" và quét mã QR do bot hiển thị (mã QR chứa identity bundle của bot).
2. App tính khóa hội thoại từ X25519 (shared secret -> HKDF-SHA256).
3. Trao đổi SDP/ICE để mở kênh P2P (xem mục 5).

Bot cũng cần danh tính của người dùng để tính cùng khóa. Cách đơn giản nhất: bot hiển thị QR của mình; người dùng quét; sau đó app hiển thị bundle SDP; người dùng copy bundle đó và dán vào bot (hoặc ngược lại). Quy trình giống mục 6 của README.

## 4. Các file ví dụ

- `tools/bot_example/gen_token.py` — tạo danh tính bot.
- `tools/bot_example/bot.py` — bot mẫu (echo) dùng Python, minh họa crypto và framing.
- `tools/bot_example/requirements.txt` — thư viện cần cài.

## 5. Trao đổi SDP/ICE (signaling thủ công)

ShadowChat không bắt buộc signaling server. Để bot và app kết nối:

1. Bot tạo offer -> in ra "local bundle" (base64 của JSON `{sdp, type, candidates}`).
2. Người dùng dán bundle của bot vào app (hoặc quét QR).
3. App tạo answer -> in ra bundle.
4. Người dùng dán bundle của app vào bot (stdin).
5. Cả hai áp dụng bundle của bên kia -> kênh WebRTC mở.

Bot mẫu `bot.py` dùng stdin/stdout để làm việc này.

## 6. Định dạng wire message

Mọi tin nhắn đi qua DataChannel là JSON UTF-8. Hai loại:

### 6.1 Tin nhắn văn bản

```json
{
  "v": 1,
  "id": "<uuid tin nhắn>",
  "conv": "<conversationId>",
  "from": "<id người gửi>",
  "to": "<id người nhận hoặc groupId>",
  "type": "text",
  "ts": 1700000000000,
  "counter": 1,
  "c": "<cipherText base64>",
  "n": "<nonce base64 (12 byte)>",
  "m": "<mac base64 (16 byte)>",
  "sig": "<chữ ký Ed25519 base64>"
}
```

- `cipherText` = AES-256-GCM(plaintext) với khóa hội thoại.
- `sig` = Ed25519_sign(senderPriv, UTF8(conv|counter|c)).
- Bên nhận kiểm tra replay (counter), giải mã, xác minh chữ ký.

### 6.2 File

Bắt đầu bằng `file_start`, sau đó nhiều `file_chunk`:

```json
{"kind":"file_start","id":"...","conv":"...","from":"...","to":"...","name":"a.png","size":1234,"total":2,"n":"...","m":"..."}
{"kind":"file_chunk","id":"...","idx":0,"data":"<base64 chunk của cipherText>"}
{"kind":"file_chunk","id":"...","idx":1,"data":"..."}
```

Bên nhận ghép các chunk theo `idx`, giải mã AES-GCM ra bytes, lưu file.

### 6.2b Tin nhắn điều khiển `group_key`

Owner nhóm gửi khóa nhóm AES-256 cho từng thành viên đã kết nối:

```json
{
  "kind": "group_key",
  "conv": "group_<groupId>",
  "from": "<id owner>",
  "to": "<id thành viên>",
  "gk": "<group key base64, đã mã hóa AES-GCM bằng wrap key>",
  "n": "<nonce base64>",
  "m": "<mac base64>",
  "sig": "<Ed25519 over group_key|conv|gk>"
}
```

- Wrap key = HKDF-SHA256(X25519(ownerPriv, memberX25519Pub), info = `group_key|<groupId>`).
- Thành viên xác minh chữ ký của owner, giải mã lấy khóa nhóm, lưu vào `ck_group_<groupId>`, rồi giải mã tin nhắn/file nhóm.
- Bot ở vai trò thành viên nhận `group_key` tự động khi kết nối với owner; bot ở vai trò owner phải gửi khóa này cho từng thành viên.

### 6.3 ConversationId

- Chat 1-1: `conv_<contactId>` (id của người còn lại? thực tế app dùng `conv_<contact.id>` của bên nhận; bot và app phải dùng **cùng** conversationId). Khuyến nghị: `conv_<id bot>` khi người dùng chat với bot, và bot dùng cùng giá trị.
- Chat nhóm: `group_<groupId>`.

## 7. Crypto chi tiết

| Mục đích | Thuật toán |
|---|---|
| Danh tính | Ed25519 (ký), X25519 (trao đổi khóa) |
| Tin nhắn | AES-256-GCM |
| Suy ra khóa hội thoại | X25519 shared secret -> HKDF-SHA256 (salt rỗng, info = conversationId, output 32 byte) |
| Chữ ký tin nhắn | Ed25519 over UTF8(`{conv}|{counter}|{c}`) |
| Chống phát lại | counter tăng dần theo hội thoại |

Lưu ý: HKDF dùng `Hkdf(hmac: Hmac.sha256(), outputLength: 32)` với `nonce` (salt) rỗng và `info` = conversationId (UTF-8). Khớp với gói `cryptography` của Dart.

## 8. Ví dụ bot echo (Python)

Xem `tools/bot_example/bot.py`. Bot mẫu:

1. Tải danh tính từ `bot_token.json`.
2. In local bundle (sau khi người dùng dán remote bundle).
3. Nhận tin nhắn, giải mã, in ra, gửi lại "Echo: ...".

Bot mẫu dùng manual bundle exchange qua stdin/stdout. Để chạy:

```bash
pip install -r requirements.txt
python3 bot.py --token bot_token.json
```

## 9. Tự host bot

- Bot là một process chạy liên tục (server của bạn). Nó giữ khóa riêng trong file an toàn.
- Có thể chạy trên VPS, Raspberry Pi, máy cá nhân.
- Vì P2P, bot cần kết nối mạng ra internet (hoặc cùng LAN với người dùng) để WebRTC hoạt động. Nếu sau NAT, có thể cần TURN server (tự host coturn).
- Bot có thể phục vụ nhiều người dùng: mỗi người dùng là một peer riêng; bot giữ danh sách peer và khóa hội thoại cho từng người.

## 10. Hạn chế hiện tại

- App chưa có HTTP API/Webhook như Telegram; bot phải implement giao thức P2P (WebRTC + crypto) như trên.
- Chưa có "BotFather": bạn tự tạo và phân phối token.
- Nhóm: bot có thể tham gia nhóm như thành viên (mesh) và nhận khóa nhóm từ owner qua `group_key`. Bot phải tự quản lý kết nối với từng thành viên.
- Chưa có push notification; bot phải chủ động poll/duy trì kết nối.

## 11. Gợi ý mở rộng

- Viết bot bằng Node.js/Go/Rust dùng `libsodium` + `node-webrtc`/`webrtc-rs`.
- Thêm webhook: bot nhận tin nhắn qua DataChannel và gọi HTTP webhook của bạn.
- Thêm lệnh `/start`, `/help` như Telegram bằng cách parse text ở phía bot.
- Lưu conversation key và peer list vào DB của bot để khôi phục sau restart.
