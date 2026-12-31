import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ShadowChat Zero MAX';

  @override
  String get createIdentityTitle => 'Create a new identity. Keys are stored in Android Keystore.';

  @override
  String get displayNameLabel => 'Display name';

  @override
  String get createIdentityButton => 'Create identity';

  @override
  String get chatListTitle => 'ShadowChat';

  @override
  String get noContacts => 'No contacts yet. Scan a QR to add.';

  @override
  String get verified => 'Verified';

  @override
  String get unverified => 'Unverified';

  @override
  String get manualConnectTitle => 'Manual P2P connect';

  @override
  String get localSdpLabel => 'Local SDP (send to peer):';

  @override
  String get remoteSdpLabel => 'Remote SDP';

  @override
  String get remoteTypeLabel => 'Remote type (offer/answer)';

  @override
  String get remoteIceLabel => 'Remote ICE candidate JSON (optional)';

  @override
  String get close => 'Close';

  @override
  String get apply => 'Apply';

  @override
  String sendError(String error) {
    return 'Send error: $error';
  }

  @override
  String get statusDirect => 'P2P direct';

  @override
  String get statusRelay => 'Via relay';

  @override
  String get statusConnecting => 'Connecting';

  @override
  String get statusFailed => 'Failed';

  @override
  String get statusDisconnected => 'Not connected';

  @override
  String get messageHint => 'Message...';

  @override
  String get myQrTitle => 'My QR code';

  @override
  String get showQrSubtitle => 'Let others scan to add you as a contact.';

  @override
  String get scanQrTitle => 'Scan QR';

  @override
  String get invalidQr => 'Invalid QR code';

  @override
  String addedContact(String name) {
    return 'Added $name';
  }

  @override
  String get qrUnsupported => 'QR scan is not supported on this platform.\nPlease use Android/iOS/macOS/Web.';

  @override
  String get securitySettingsTitle => 'Security settings';

  @override
  String get keyManagement => 'Manage encryption keys';

  @override
  String get backupData => 'Backup encrypted data';

  @override
  String get wipeIdentity => 'Wipe identity';

  @override
  String get settingsNote => 'Messages and files are sent peer-to-peer over the encrypted data channel. No server relays content. Connection setup is done manually (or via QR) without a server.';

  @override
  String backupSaved(String path) {
    return 'Saved: $path';
  }

  @override
  String get keyManagementTitle => 'Key management';

  @override
  String get conversationIdLabel => 'Conversation ID';

  @override
  String get rotateKey => 'Rotate key';

  @override
  String get revokeKey => 'Revoke key';

  @override
  String get rotated => 'Key rotated';

  @override
  String get revoked => 'Key revoked';

  @override
  String get keyInfo => 'Each conversation has its own AES-256 key. Rotate creates a new key (increases generation). Revoke marks the old key.';

  @override
  String get androidKeystoreNote => 'Create a new identity. Keys are stored in Android Keystore.';

  @override
  String get language => 'Language';

  @override
  String get menu => 'Menu';

  @override
  String get profile => 'Profile';

  @override
  String get myQr => 'My QR';

  @override
  String get scanQr => 'Scan QR';

  @override
  String get newGroup => 'New group';

  @override
  String get newChat => 'New chat';

  @override
  String get bots => 'Bots';

  @override
  String get settings => 'Settings';

  @override
  String get groupLabel => 'Group';

  @override
  String get search => 'Search';

  @override
  String get searchHint => 'Search chats and messages';

  @override
  String get searchChats => 'Chats';

  @override
  String get searchMessages => 'Messages';

  @override
  String get noResults => 'No results';

  @override
  String get selectChat => 'Select a chat to start messaging';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get emoji => 'Emoji';

  @override
  String youPrefix(String text) {
    return 'You: $text';
  }

  @override
  String get chatActions => 'Chat options';

  @override
  String get pinChat => 'Pin';

  @override
  String get unpinChat => 'Unpin';

  @override
  String get muteChat => 'Mute notifications';

  @override
  String get unmuteChat => 'Unmute notifications';

  @override
  String get archiveChat => 'Archive';

  @override
  String get unarchiveChat => 'Unarchive';

  @override
  String get archivedChats => 'Archived';

  @override
  String get noArchivedChats => 'No archived chats';

  @override
  String get editMessage => 'Edit message';

  @override
  String get edited => 'edited';

  @override
  String get editHint => 'Enter new text';

  @override
  String get save => 'Save';

  @override
  String get react => 'React';

  @override
  String get pinMessage => 'Pin message';

  @override
  String get unpinMessage => 'Unpin message';

  @override
  String get pinnedMessage => 'Pinned message';
}
