import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
    Locale('zh')
  ];

  /// Application title
  ///
  /// In en, this message translates to:
  /// **'ShadowChat Zero MAX'**
  String get appTitle;

  /// No description provided for @createIdentityTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a new identity. Keys are stored in Android Keystore.'**
  String get createIdentityTitle;

  /// No description provided for @displayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayNameLabel;

  /// No description provided for @createIdentityButton.
  ///
  /// In en, this message translates to:
  /// **'Create identity'**
  String get createIdentityButton;

  /// No description provided for @chatListTitle.
  ///
  /// In en, this message translates to:
  /// **'ShadowChat'**
  String get chatListTitle;

  /// No description provided for @noContacts.
  ///
  /// In en, this message translates to:
  /// **'No contacts yet. Scan a QR to add.'**
  String get noContacts;

  /// No description provided for @verified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get verified;

  /// No description provided for @unverified.
  ///
  /// In en, this message translates to:
  /// **'Unverified'**
  String get unverified;

  /// No description provided for @manualConnectTitle.
  ///
  /// In en, this message translates to:
  /// **'Manual P2P connect'**
  String get manualConnectTitle;

  /// No description provided for @localSdpLabel.
  ///
  /// In en, this message translates to:
  /// **'Local SDP (send to peer):'**
  String get localSdpLabel;

  /// No description provided for @remoteSdpLabel.
  ///
  /// In en, this message translates to:
  /// **'Remote SDP'**
  String get remoteSdpLabel;

  /// No description provided for @remoteTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Remote type (offer/answer)'**
  String get remoteTypeLabel;

  /// No description provided for @remoteIceLabel.
  ///
  /// In en, this message translates to:
  /// **'Remote ICE candidate JSON (optional)'**
  String get remoteIceLabel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @sendError.
  ///
  /// In en, this message translates to:
  /// **'Send error: {error}'**
  String sendError(String error);

  /// No description provided for @statusDirect.
  ///
  /// In en, this message translates to:
  /// **'P2P direct'**
  String get statusDirect;

  /// No description provided for @statusRelay.
  ///
  /// In en, this message translates to:
  /// **'Via relay'**
  String get statusRelay;

  /// No description provided for @statusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get statusConnecting;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get statusFailed;

  /// No description provided for @statusDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get statusDisconnected;

  /// No description provided for @messageHint.
  ///
  /// In en, this message translates to:
  /// **'Message...'**
  String get messageHint;

  /// No description provided for @myQrTitle.
  ///
  /// In en, this message translates to:
  /// **'My QR code'**
  String get myQrTitle;

  /// No description provided for @showQrSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Let others scan to add you as a contact.'**
  String get showQrSubtitle;

  /// No description provided for @scanQrTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get scanQrTitle;

  /// No description provided for @invalidQr.
  ///
  /// In en, this message translates to:
  /// **'Invalid QR code'**
  String get invalidQr;

  /// No description provided for @addedContact.
  ///
  /// In en, this message translates to:
  /// **'Added {name}'**
  String addedContact(String name);

  /// No description provided for @qrUnsupported.
  ///
  /// In en, this message translates to:
  /// **'QR scan is not supported on this platform.\nPlease use Android/iOS/macOS/Web.'**
  String get qrUnsupported;

  /// No description provided for @securitySettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Security settings'**
  String get securitySettingsTitle;

  /// No description provided for @keyManagement.
  ///
  /// In en, this message translates to:
  /// **'Manage encryption keys'**
  String get keyManagement;

  /// No description provided for @backupData.
  ///
  /// In en, this message translates to:
  /// **'Backup encrypted data'**
  String get backupData;

  /// No description provided for @wipeIdentity.
  ///
  /// In en, this message translates to:
  /// **'Wipe identity'**
  String get wipeIdentity;

  /// No description provided for @settingsNote.
  ///
  /// In en, this message translates to:
  /// **'Messages and files are sent peer-to-peer over the encrypted data channel. No server relays content. Connection setup is done manually (or via QR) without a server.'**
  String get settingsNote;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved: {path}'**
  String backupSaved(String path);

  /// No description provided for @keyManagementTitle.
  ///
  /// In en, this message translates to:
  /// **'Key management'**
  String get keyManagementTitle;

  /// No description provided for @conversationIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Conversation ID'**
  String get conversationIdLabel;

  /// No description provided for @rotateKey.
  ///
  /// In en, this message translates to:
  /// **'Rotate key'**
  String get rotateKey;

  /// No description provided for @revokeKey.
  ///
  /// In en, this message translates to:
  /// **'Revoke key'**
  String get revokeKey;

  /// No description provided for @rotated.
  ///
  /// In en, this message translates to:
  /// **'Key rotated'**
  String get rotated;

  /// No description provided for @revoked.
  ///
  /// In en, this message translates to:
  /// **'Key revoked'**
  String get revoked;

  /// No description provided for @keyInfo.
  ///
  /// In en, this message translates to:
  /// **'Each conversation has its own AES-256 key. Rotate creates a new key (increases generation). Revoke marks the old key.'**
  String get keyInfo;

  /// No description provided for @androidKeystoreNote.
  ///
  /// In en, this message translates to:
  /// **'Create a new identity. Keys are stored in Android Keystore.'**
  String get androidKeystoreNote;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @menu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menu;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @myQr.
  ///
  /// In en, this message translates to:
  /// **'My QR'**
  String get myQr;

  /// No description provided for @scanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get scanQr;

  /// No description provided for @newGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get newGroup;

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get newChat;

  /// No description provided for @bots.
  ///
  /// In en, this message translates to:
  /// **'Bots'**
  String get bots;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @groupLabel.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get groupLabel;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search chats and messages'**
  String get searchHint;

  /// No description provided for @searchChats.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get searchChats;

  /// No description provided for @searchMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get searchMessages;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get noResults;

  /// No description provided for @selectChat.
  ///
  /// In en, this message translates to:
  /// **'Select a chat to start messaging'**
  String get selectChat;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @emoji.
  ///
  /// In en, this message translates to:
  /// **'Emoji'**
  String get emoji;

  /// No description provided for @youPrefix.
  ///
  /// In en, this message translates to:
  /// **'You: {text}'**
  String youPrefix(String text);

  /// No description provided for @chatActions.
  ///
  /// In en, this message translates to:
  /// **'Chat options'**
  String get chatActions;

  /// No description provided for @pinChat.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pinChat;

  /// No description provided for @unpinChat.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpinChat;

  /// No description provided for @muteChat.
  ///
  /// In en, this message translates to:
  /// **'Mute notifications'**
  String get muteChat;

  /// No description provided for @unmuteChat.
  ///
  /// In en, this message translates to:
  /// **'Unmute notifications'**
  String get unmuteChat;

  /// No description provided for @archiveChat.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archiveChat;

  /// No description provided for @unarchiveChat.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get unarchiveChat;

  /// No description provided for @archivedChats.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archivedChats;

  /// No description provided for @noArchivedChats.
  ///
  /// In en, this message translates to:
  /// **'No archived chats'**
  String get noArchivedChats;

  /// No description provided for @editMessage.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get editMessage;

  /// No description provided for @edited.
  ///
  /// In en, this message translates to:
  /// **'edited'**
  String get edited;

  /// No description provided for @editHint.
  ///
  /// In en, this message translates to:
  /// **'Enter new text'**
  String get editHint;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @react.
  ///
  /// In en, this message translates to:
  /// **'React'**
  String get react;

  /// No description provided for @pinMessage.
  ///
  /// In en, this message translates to:
  /// **'Pin message'**
  String get pinMessage;

  /// No description provided for @unpinMessage.
  ///
  /// In en, this message translates to:
  /// **'Unpin message'**
  String get unpinMessage;

  /// No description provided for @pinnedMessage.
  ///
  /// In en, this message translates to:
  /// **'Pinned message'**
  String get pinnedMessage;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'vi', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en': return AppLocalizationsEn();
    case 'vi': return AppLocalizationsVi();
    case 'zh': return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
