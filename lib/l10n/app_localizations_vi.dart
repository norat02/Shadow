import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'ShadowChat Zero MAX';

  @override
  String get createIdentityTitle => 'Tạo danh tính mới. Khóa được lưu trong Android Keystore.';

  @override
  String get displayNameLabel => 'Tên hiển thị';

  @override
  String get createIdentityButton => 'Tạo danh tính';

  @override
  String get chatListTitle => 'ShadowChat';

  @override
  String get noContacts => 'Chưa có liên hệ. Quét QR để thêm.';

  @override
  String get verified => 'Đã xác minh';

  @override
  String get unverified => 'Chưa xác minh';

  @override
  String get manualConnectTitle => 'Kết nối P2P thủ công';

  @override
  String get localSdpLabel => 'Local SDP (gửi cho đối phương):';

  @override
  String get remoteSdpLabel => 'Remote SDP';

  @override
  String get remoteTypeLabel => 'Remote type (offer/answer)';

  @override
  String get remoteIceLabel => 'Remote ICE candidate JSON (tùy chọn)';

  @override
  String get close => 'Đóng';

  @override
  String get apply => 'Áp dụng';

  @override
  String sendError(String error) {
    return 'Gửi lỗi: $error';
  }

  @override
  String get statusDirect => 'P2P trực tiếp';

  @override
  String get statusRelay => 'Qua relay';

  @override
  String get statusConnecting => 'Đang kết nối';

  @override
  String get statusFailed => 'Lỗi';

  @override
  String get statusDisconnected => 'Chưa kết nối';

  @override
  String get messageHint => 'Tin nhắn...';

  @override
  String get myQrTitle => 'Mã QR của tôi';

  @override
  String get showQrSubtitle => 'Cho người khác quét để thêm liên hệ.';

  @override
  String get scanQrTitle => 'Quét QR';

  @override
  String get invalidQr => 'QR không hợp lệ';

  @override
  String addedContact(String name) {
    return 'Đã thêm $name';
  }

  @override
  String get qrUnsupported => 'Quét QR không hỗ trợ trên nền tảng này.\nVui lòng dùng Android/iOS/macOS/Web.';

  @override
  String get securitySettingsTitle => 'Cài đặt bảo mật';

  @override
  String get keyManagement => 'Quản lý khóa mã hóa';

  @override
  String get backupData => 'Sao lưu dữ liệu đã mã hóa';

  @override
  String get wipeIdentity => 'Xóa danh tính (wipe)';

  @override
  String get settingsNote => 'Tin nhắn và file được gửi trực tiếp peer-to-peer qua kênh dữ liệu mã hóa. Không có máy chủ nào chuyển tiếp nội dung. Thiết lập kết nối thực hiện thủ công (hoặc qua QR) không cần server.';

  @override
  String backupSaved(String path) {
    return 'Đã lưu: $path';
  }

  @override
  String get keyManagementTitle => 'Quản lý khóa';

  @override
  String get conversationIdLabel => 'ID cuộc trò chuyện';

  @override
  String get rotateKey => 'Xoay khóa';

  @override
  String get revokeKey => 'Thu hồi khóa';

  @override
  String get rotated => 'Đã xoay khóa';

  @override
  String get revoked => 'Đã thu hồi khóa';

  @override
  String get keyInfo => 'Mỗi cuộc trò chuyện có khóa AES-256 riêng. Xoay khóa tạo khóa mới (tăng generation). Thu hồi đánh dấu khóa cũ.';

  @override
  String get androidKeystoreNote => 'Tạo danh tính mới. Khóa được lưu trong Android Keystore.';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get menu => 'Menu';

  @override
  String get profile => 'Hồ sơ';

  @override
  String get myQr => 'QR của tôi';

  @override
  String get scanQr => 'Quét QR';

  @override
  String get newGroup => 'Nhóm mới';

  @override
  String get newChat => 'Cuộc trò chuyện mới';

  @override
  String get bots => 'Bot';

  @override
  String get settings => 'Cài đặt';

  @override
  String get groupLabel => 'Nhóm';

  @override
  String get search => 'Tìm kiếm';

  @override
  String get searchHint => 'Tìm cuộc trò chuyện và tin nhắn';

  @override
  String get searchChats => 'Cuộc trò chuyện';

  @override
  String get searchMessages => 'Tin nhắn';

  @override
  String get noResults => 'Không có kết quả';

  @override
  String get selectChat => 'Chọn cuộc trò chuyện để nhắn tin';

  @override
  String get today => 'Hôm nay';

  @override
  String get yesterday => 'Hôm qua';

  @override
  String get emoji => 'Emoji';

  @override
  String youPrefix(String text) {
    return 'Bạn: $text';
  }

  @override
  String get chatActions => 'Tùy chọn trò chuyện';

  @override
  String get pinChat => 'Ghim';

  @override
  String get unpinChat => 'Bỏ ghim';

  @override
  String get muteChat => 'Tắt thông báo';

  @override
  String get unmuteChat => 'Bật thông báo';

  @override
  String get archiveChat => 'Lưu trữ';

  @override
  String get unarchiveChat => 'Bỏ lưu trữ';

  @override
  String get archivedChats => 'Đã lưu trữ';

  @override
  String get noArchivedChats => 'Không có cuộc trò chuyện lưu trữ';

  @override
  String get editMessage => 'Sửa tin nhắn';

  @override
  String get edited => 'đã sửa';

  @override
  String get editHint => 'Nhập nội dung mới';

  @override
  String get save => 'Lưu';

  @override
  String get react => 'Biểu cảm';

  @override
  String get pinMessage => 'Ghim tin nhắn';

  @override
  String get unpinMessage => 'Bỏ ghim tin nhắn';

  @override
  String get pinnedMessage => 'Tin nhắn đã ghim';
}
