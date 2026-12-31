import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'ShadowChat Zero MAX';

  @override
  String get createIdentityTitle => '创建新身份。密钥存储在 Android Keystore 中。';

  @override
  String get displayNameLabel => '显示名称';

  @override
  String get createIdentityButton => '创建身份';

  @override
  String get chatListTitle => 'ShadowChat';

  @override
  String get noContacts => '暂无联系人。扫描二维码添加。';

  @override
  String get verified => '已验证';

  @override
  String get unverified => '未验证';

  @override
  String get manualConnectTitle => '手动 P2P 连接';

  @override
  String get localSdpLabel => '本地 SDP（发送给对方）：';

  @override
  String get remoteSdpLabel => '远程 SDP';

  @override
  String get remoteTypeLabel => '远程类型 (offer/answer)';

  @override
  String get remoteIceLabel => '远程 ICE 候选 JSON（可选）';

  @override
  String get close => '关闭';

  @override
  String get apply => '应用';

  @override
  String sendError(String error) {
    return '发送失败：$error';
  }

  @override
  String get statusDirect => 'P2P 直连';

  @override
  String get statusRelay => '经中继';

  @override
  String get statusConnecting => '连接中';

  @override
  String get statusFailed => '失败';

  @override
  String get statusDisconnected => '未连接';

  @override
  String get messageHint => '消息...';

  @override
  String get myQrTitle => '我的二维码';

  @override
  String get showQrSubtitle => '让他人扫描以添加联系人。';

  @override
  String get scanQrTitle => '扫描二维码';

  @override
  String get invalidQr => '无效的二维码';

  @override
  String addedContact(String name) {
    return '已添加 $name';
  }

  @override
  String get qrUnsupported => '此平台不支持扫描二维码。\n请使用 Android/iOS/macOS/Web。';

  @override
  String get securitySettingsTitle => '安全设置';

  @override
  String get keyManagement => '管理加密密钥';

  @override
  String get backupData => '备份加密数据';

  @override
  String get wipeIdentity => '清除身份（wipe）';

  @override
  String get settingsNote => '消息和文件通过加密的数据通道点对点发送。没有服务器转发内容。连接建立手动完成（或通过二维码），无需服务器。';

  @override
  String backupSaved(String path) {
    return '已保存：$path';
  }

  @override
  String get keyManagementTitle => '密钥管理';

  @override
  String get conversationIdLabel => '会话 ID';

  @override
  String get rotateKey => '轮换密钥';

  @override
  String get revokeKey => '吊销密钥';

  @override
  String get rotated => '密钥已轮换';

  @override
  String get revoked => '密钥已吊销';

  @override
  String get keyInfo => '每个会话都有独立的 AES-256 密钥。轮换会创建新密钥（增加 generation）。吊销会标记旧密钥。';

  @override
  String get androidKeystoreNote => '创建新身份。密钥存储在 Android Keystore 中。';

  @override
  String get language => '语言';

  @override
  String get menu => '菜单';

  @override
  String get profile => '个人资料';

  @override
  String get myQr => '我的二维码';

  @override
  String get scanQr => '扫描二维码';

  @override
  String get newGroup => '新群组';

  @override
  String get newChat => '新聊天';

  @override
  String get bots => '机器人';

  @override
  String get settings => '设置';

  @override
  String get groupLabel => '群组';

  @override
  String get search => '搜索';

  @override
  String get searchHint => '搜索聊天和消息';

  @override
  String get searchChats => '聊天';

  @override
  String get searchMessages => '消息';

  @override
  String get noResults => '没有结果';

  @override
  String get selectChat => '选择聊天开始发消息';

  @override
  String get today => '今天';

  @override
  String get yesterday => '昨天';

  @override
  String get emoji => '表情';

  @override
  String youPrefix(String text) {
    return '你：$text';
  }

  @override
  String get chatActions => '聊天选项';

  @override
  String get pinChat => '置顶';

  @override
  String get unpinChat => '取消置顶';

  @override
  String get muteChat => '静音';

  @override
  String get unmuteChat => '取消静音';

  @override
  String get archiveChat => '归档';

  @override
  String get unarchiveChat => '取消归档';

  @override
  String get archivedChats => '已归档';

  @override
  String get noArchivedChats => '没有已归档的聊天';

  @override
  String get editMessage => '编辑消息';

  @override
  String get edited => '已编辑';

  @override
  String get editHint => '输入新内容';

  @override
  String get save => '保存';

  @override
  String get react => '回应';

  @override
  String get pinMessage => '置顶消息';

  @override
  String get unpinMessage => '取消置顶消息';

  @override
  String get pinnedMessage => '已置顶消息';
}
