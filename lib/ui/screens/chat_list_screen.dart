import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../models/group.dart';
import '../../models/identity.dart';
import '../../models/message.dart';
import '../../services/chat_service.dart';
import '../../services/contact_service.dart';
import '../../services/group_service.dart';
import '../../services/identity_service.dart';
import '../../services/session_service.dart';
import '../../theme.dart';
import '../widgets/message_bubble.dart';
import 'chat_screen.dart';
import 'group_chat_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});
  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _searchCtrl = TextEditingController();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  List<Contact> _contacts = [];
  List<Group> _groups = [];
  List<Conversation> _conversations = [];
  Map<String, Message> _latest = {};
  Identity? _identity;
  bool _searching = false;
  String _query = '';
  List<Message> _msgResults = [];
  int _searchToken = 0;
  String? _selectedConvId;
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final contactService = context.read<ContactService>();
    final groupService = context.read<GroupService>();
    final chatService = context.read<ChatService>();
    final identityService = context.read<IdentityService>();
    final c = await contactService.all();
    final g = await groupService.groups();
    final convs = await chatService.conversations();
    final latest = await chatService.latestMessages();
    Identity? identity;
    try {
      identity = await identityService.load();
    } catch (_) {
      identity = null;
    }
    if (!mounted) return;
    setState(() {
      _contacts = c;
      _groups = g;
      _conversations = convs;
      _latest = latest;
      _identity = identity;
    });
    if (_query.trim().isNotEmpty) _runSearch(_query);
  }

  Conversation? _convFor(String id) {
    for (final c in _conversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  bool get _isWide => MediaQuery.of(context).size.width >= 800;

  Future<void> _openChat(Contact contact) async {
    final chat = context.read<ChatService>();
    final convId = 'conv_${contact.id}';
    final existing = await chat.getConversation(convId);
    if (existing == null) {
      await chat.upsertConversation(
        Conversation(id: convId, contactId: contact.id),
      );
    }
    if (!mounted) return;
    if (_isWide) {
      setState(() => _selectedConvId = convId);
      return;
    }
    await Navigator.pushNamed(context, '/chat', arguments: {
      'contact': contact,
      'conversationId': convId,
    });
    if (mounted) _load();
  }

  Future<void> _openGroup(Group group) async {
    final convId = 'group_${group.id}';
    final chat = context.read<ChatService>();
    final existing = await chat.getConversation(convId);
    if (existing == null) {
      await chat.upsertConversation(
        Conversation(id: convId, groupId: group.id, isGroup: true),
      );
    }
    if (!mounted) return;
    if (_isWide) {
      setState(() => _selectedConvId = convId);
      return;
    }
    await Navigator.pushNamed(context, '/group-chat', arguments: {
      'group': group,
    });
    if (mounted) _load();
  }

  Future<void> _openConversation(String convId) async {
    Contact? contact;
    Group? group;
    if (convId.startsWith('conv_')) {
      final id = convId.substring('conv_'.length);
      for (final c in _contacts) {
        if (c.id == id) contact = c;
      }
    } else if (convId.startsWith('group_')) {
      final id = convId.substring('group_'.length);
      for (final g in _groups) {
        if (g.id == id) group = g;
      }
    }
    if (contact != null) {
      await _openChat(contact);
    } else if (group != null) {
      await _openGroup(group);
    }
  }

  Future<void> _ensureConversation(String convId) async {
    final chat = context.read<ChatService>();
    final existing = await chat.getConversation(convId);
    if (existing != null) return;
    if (convId.startsWith('group_')) {
      await chat.upsertConversation(Conversation(
        id: convId,
        groupId: convId.substring('group_'.length),
        isGroup: true,
      ));
    } else if (convId.startsWith('conv_')) {
      await chat.upsertConversation(Conversation(
        id: convId,
        contactId: convId.substring('conv_'.length),
      ));
    }
  }

  Future<void> _togglePin(_RowData r) async {
    final chat = context.read<ChatService>();
    await _ensureConversation(r.convId);
    final pinned = r.conv?.isPinned ?? false;
    await chat.updateConversationSettings(
          r.convId,
          isPinned: !pinned,
        );
    if (mounted) _load();
  }

  Future<void> _toggleMute(_RowData r) async {
    final chat = context.read<ChatService>();
    await _ensureConversation(r.convId);
    final muted = r.conv?.isMuted ?? false;
    await chat.updateConversationSettings(
          r.convId,
          isMuted: !muted,
        );
    if (mounted) _load();
  }

  Future<void> _toggleArchive(_RowData r) async {
    final chat = context.read<ChatService>();
    await _ensureConversation(r.convId);
    final archived = r.conv?.isArchived ?? false;
    await chat.updateConversationSettings(
          r.convId,
          isArchived: !archived,
        );
    if (mounted) _load();
  }

  Future<void> _showChatActions(_RowData r) async {
    final l10n = AppLocalizations.of(context);
    final pinned = r.conv?.isPinned ?? false;
    final muted = r.conv?.isMuted ?? false;
    final archived = r.conv?.isArchived ?? false;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                l10n.chatActions,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ListTile(
              leading: Icon(pinned
                  ? Icons.push_pin_outlined
                  : Icons.push_pin_outlined),
              title: Text(pinned ? l10n.unpinChat : l10n.pinChat),
              onTap: () {
                Navigator.pop(ctx);
                _togglePin(r);
              },
            ),
            ListTile(
              leading: Icon(muted
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined),
              title: Text(muted ? l10n.unmuteChat : l10n.muteChat),
              onTap: () {
                Navigator.pop(ctx);
                _toggleMute(r);
              },
            ),
            ListTile(
              leading: Icon(archived
                  ? Icons.unarchive_outlined
                  : Icons.archive_outlined),
              title: Text(archived ? l10n.unarchiveChat : l10n.archiveChat),
              onTap: () {
                Navigator.pop(ctx);
                _toggleArchive(r);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatItem(_RowData r) {
    final last = r.last;
    final selfId = context.read<SessionService>().self?.id;
    final isMe = last != null && last.senderId == selfId;
    final archived = r.conv?.isArchived == true;
    final pinned = r.conv?.isPinned == true;
    final muted = r.conv?.isMuted == true;
    final subtitle = last == null ? r.fallbackSubtitle : _preview(last);
    final row = _ChatRow(
      title: r.title,
      subtitle: subtitle,
      icon: r.icon,
      initials: r.initials,
      color: r.color,
      time: _timeLabel(last?.createdAt ?? r.conv?.lastMessageAt),
      unread: r.conv?.unreadCount ?? 0,
      outgoingStatus: isMe ? last.status : null,
      selected: _isWide && _selectedConvId == r.convId,
      pinned: pinned,
      muted: muted,
      onLongPress: () => _showChatActions(r),
      onTap: r.onTap,
    );
    return Dismissible(
      key: ValueKey('row_${r.convId}'),
      direction: DismissDirection.horizontal,
      background: Container(
        color: ShadowTheme.purple,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        child: Icon(
          pinned ? Icons.push_pin_outlined : Icons.push_pin,
          color: Colors.white,
        ),
      ),
      secondaryBackground: Container(
        color: Colors.orange,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: Icon(
          archived ? Icons.unarchive_outlined : Icons.archive_outlined,
          color: Colors.white,
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await _togglePin(r);
        } else {
          await _toggleArchive(r);
        }
        return false;
      },
      child: row,
    );
  }

  Future<void> _startNewChat() async {
    if (_contacts.isEmpty) {
      await Navigator.pushNamed(context, '/qr-scan');
      if (mounted) _load();
      return;
    }
    final chosen = await showModalBottomSheet<Contact>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                AppLocalizations.of(context).newChat,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: _contacts
                    .map(
                      (c) => ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              ShadowTheme.avatarColor(c.displayName),
                          child: Text(
                            c.displayName.isNotEmpty
                                ? c.displayName[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        title: Text(c.displayName),
                        onTap: () => Navigator.pop(ctx, c),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) await _openChat(chosen);
  }

  void _startSearch() {
    setState(() => _searching = true);
  }

  void _stopSearch() {
    _searchCtrl.clear();
    setState(() {
      _searching = false;
      _query = '';
      _msgResults = [];
    });
  }

  Future<void> _runSearch(String value) async {
    final q = value.trim();
    final token = ++_searchToken;
    if (q.isEmpty) {
      if (mounted) setState(() => _msgResults = []);
      return;
    }
    final results =
        await context.read<ChatService>().searchMessages(q);
    if (!mounted || token != _searchToken) return;
    setState(() => _msgResults = results);
  }

  String _timeLabel(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.day == now.day &&
        dt.month == now.month &&
        dt.year == now.year) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}';
  }

  String _preview(Message m) {
    final l10n = AppLocalizations.of(context);
    final text = messagePreview(m);
    final selfId = context.read<SessionService>().self?.id;
    if (m.senderId == selfId) {
      return l10n.youPrefix(text);
    }
    return text;
  }

  List<_RowData> _rows() {
    final rows = <_RowData>[];
    for (final g in _groups) {
      final convId = 'group_${g.id}';
      rows.add(_RowData(
        convId: convId,
        title: g.name,
        icon: Icons.group,
        color: ShadowTheme.avatarColor(g.name),
        conv: _convFor(convId),
        last: _latest[convId],
        onTap: () => _openGroup(g),
        fallbackSubtitle: AppLocalizations.of(context).groupLabel,
      ));
    }
    for (final c in _contacts) {
      final convId = 'conv_${c.id}';
      rows.add(_RowData(
        convId: convId,
        title: c.displayName,
        icon: c.verified ? null : Icons.person,
        initials: c.displayName.isNotEmpty
            ? c.displayName[0].toUpperCase()
            : '?',
        color: ShadowTheme.avatarColor(c.displayName),
        conv: _convFor(convId),
        last: _latest[convId],
        onTap: () => _openChat(c),
        fallbackSubtitle: c.verified
            ? AppLocalizations.of(context).verified
            : AppLocalizations.of(context).unverified,
      ));
    }
    rows.sort((a, b) {
      final pinA = a.conv?.isPinned == true;
      final pinB = b.conv?.isPinned == true;
      if (pinA != pinB) return pinA ? -1 : 1;
      final ta = a.last?.createdAt ?? a.conv?.lastMessageAt;
      final tb = b.last?.createdAt ?? b.conv?.lastMessageAt;
      if (ta == null && tb == null) return 0;
      if (ta == null) return 1;
      if (tb == null) return -1;
      return tb.compareTo(ta);
    });
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final wide = _isWide;
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(context),
      floatingActionButton: FloatingActionButton(
        onPressed: _startNewChat,
        tooltip: AppLocalizations.of(context).newChat,
        child: const Icon(Icons.chat),
      ),
      appBar: wide ? null : _buildAppBar(context),
      body: wide ? _buildWide(context) : _buildBody(context),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_showArchived) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => setState(() => _showArchived = false),
        ),
        title: Text(l10n.archivedChats),
      );
    }
    if (_searching) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _stopSearch,
        ),
        title: TextField(
          controller: _searchCtrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (v) {
            setState(() => _query = v);
            _runSearch(v);
          },
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            filled: false,
            border: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _searchCtrl.clear();
                setState(() {
                  _query = '';
                  _msgResults = [];
                });
              },
            ),
        ],
      );
    }
    return AppBar(
      title: Text(l10n.chatListTitle),
      actions: [
        IconButton(
          icon: const Icon(Icons.search),
          tooltip: l10n.search,
          onPressed: _startSearch,
        ),
      ],
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = _identity?.displayName ?? l10n.appTitle;
    final id = _identity?.id ?? '';
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              color: ShadowTheme.surfaceOf(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: ShadowTheme.avatarColor(name),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (id.isNotEmpty)
                    Text(
                      id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: ShadowTheme.mutedOf(context),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(l10n.profile),
                    onTap: () {
                      Navigator.pop(context);
                      _showProfile();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.qr_code_2),
                    title: Text(l10n.myQr),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, '/qr-show');
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.qr_code_scanner),
                    title: Text(l10n.scanQr),
                    onTap: () async {
                      Navigator.pop(context);
                      await Navigator.pushNamed(context, '/qr-scan');
                      if (mounted) _load();
                    },
                  ),
                  Divider(color: ShadowTheme.mutedOf(context).withOpacity(0.2)),
                  ListTile(
                    leading: const Icon(Icons.group_add_outlined),
                    title: Text(l10n.newGroup),
                    onTap: () async {
                      Navigator.pop(context);
                      final g = await Navigator.pushNamed(context, '/create-group');
                      if (g != null) _load();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.smart_toy_outlined),
                    title: Text(l10n.bots),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, '/bots');
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: Text(l10n.settings),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, '/settings');
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showProfile() {
    final l10n = AppLocalizations.of(context);
    final name = _identity?.displayName ?? l10n.appTitle;
    final id = _identity?.id ?? '';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.profile),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (id.isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText(id),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  Widget _buildWide(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        SizedBox(
          width: 340,
          child: Container(
            color: ShadowTheme.surfaceOf(context),
            child: Column(
              children: [
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                    child: Row(
                      children: [
                        IconButton(
                          icon: Icon(_showArchived
                              ? Icons.arrow_back
                              : Icons.menu),
                          tooltip: _showArchived ? l10n.close : l10n.menu,
                          onPressed: () {
                            if (_showArchived) {
                              setState(() => _showArchived = false);
                            } else {
                              _scaffoldKey.currentState?.openDrawer();
                            }
                          },
                        ),
                        Expanded(
                          child: Text(
                            _showArchived
                                ? l10n.archivedChats
                                : l10n.chatListTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(_searching ? Icons.close : Icons.search),
                          tooltip: l10n.search,
                          onPressed: _searching ? _stopSearch : _startSearch,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_searching)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) {
                        setState(() => _query = v);
                        _runSearch(v);
                      },
                      decoration: InputDecoration(
                        hintText: l10n.searchHint,
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                      ),
                    ),
                  ),
                Expanded(child: _buildBody(context)),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: _buildRightPane(context)),
      ],
    );
  }

  Widget _buildRightPane(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final convId = _selectedConvId;
    if (convId != null) {
      if (convId.startsWith('group_')) {
        final id = convId.substring('group_'.length);
        for (final g in _groups) {
          if (g.id == id) {
            return GroupChatScreen(key: ValueKey(convId), group: g);
          }
        }
      } else if (convId.startsWith('conv_')) {
        final id = convId.substring('conv_'.length);
        for (final c in _contacts) {
          if (c.id == id) {
            return ChatScreen(
              key: ValueKey(convId),
              contact: c,
              conversationId: convId,
            );
          }
        }
      }
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: ShadowTheme.mutedOf(context),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.selectChat,
            style: TextStyle(color: ShadowTheme.mutedOf(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final q = _query.trim();
    if (q.isNotEmpty) return _buildSearchResults(context, q);
    if (_contacts.isEmpty && _groups.isEmpty && _conversations.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.6,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 64,
                      color: ShadowTheme.mutedOf(context),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppLocalizations.of(context).noContacts,
                      style: TextStyle(color: ShadowTheme.mutedOf(context)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    final all = _rows();
    final archivedCount =
        all.where((r) => r.conv?.isArchived == true).length;
    final rows = _showArchived
        ? all.where((r) => r.conv?.isArchived == true).toList()
        : all.where((r) => r.conv?.isArchived != true).toList();
    final headerCount = (!_showArchived && archivedCount > 0) ? 1 : 0;
    if (_showArchived && rows.isEmpty) {
      return Center(
        child: Text(
          l10n.noArchivedChats,
          style: TextStyle(color: ShadowTheme.mutedOf(context)),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 80),
        itemCount: rows.length + headerCount,
        separatorBuilder: (_, __) => const Divider(indent: 78),
        itemBuilder: (ctx, i) {
          if (i < headerCount) {
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: ShadowTheme.cardOf(context),
                child: Icon(
                  Icons.archive_outlined,
                  color: ShadowTheme.mutedOf(context),
                ),
              ),
              title: Text(l10n.archivedChats),
              trailing: Text(
                '$archivedCount',
                style: TextStyle(color: ShadowTheme.mutedOf(context)),
              ),
              onTap: () => setState(() => _showArchived = true),
            );
          }
          return _buildChatItem(rows[i - headerCount]);
        },
      ),
    );
  }

  Widget _buildSearchResults(BuildContext context, String q) {
    final l10n = AppLocalizations.of(context);
    final lower = q.toLowerCase();
    final rows = _rows()
        .where((r) => r.title.toLowerCase().contains(lower))
        .toList();
    final children = <Widget>[];
    if (rows.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          l10n.searchChats,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ShadowTheme.mutedOf(context),
          ),
        ),
      ));
      for (final r in rows) {
        final last = r.last;
        final selfId = context.read<SessionService>().self?.id;
        final isMe = last != null && last.senderId == selfId;
        children.add(_ChatRow(
          title: r.title,
          subtitle: last == null ? r.fallbackSubtitle : _preview(last),
          icon: r.icon,
          initials: r.initials,
          color: r.color,
          time: _timeLabel(last?.createdAt ?? r.conv?.lastMessageAt),
          unread: r.conv?.unreadCount ?? 0,
          outgoingStatus: isMe ? last.status : null,
          onTap: r.onTap,
        ));
      }
    }
    if (_msgResults.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          l10n.searchMessages,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ShadowTheme.mutedOf(context),
          ),
        ),
      ));
      for (final m in _msgResults) {
        String title = m.conversationId;
        _RowData? row;
        for (final r in _rows()) {
          if (r.convId == m.conversationId) {
            row = r;
            title = r.title;
            break;
          }
        }
        final selfId = context.read<SessionService>().self?.id;
        final isMe = m.senderId == selfId;
        children.add(_ChatRow(
          title: title,
          subtitle: messagePreview(m),
          icon: row?.icon ?? Icons.chat_bubble_outline,
          initials: row?.initials,
          color: row?.color ?? ShadowTheme.avatarColor(title),
          time: _timeLabel(m.createdAt),
          unread: 0,
          outgoingStatus: isMe ? m.status : null,
          onTap: () => _openConversation(m.conversationId),
        ));
      }
    }
    if (children.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 60),
          child: Center(
            child: Text(
              l10n.noResults,
              style: TextStyle(color: ShadowTheme.mutedOf(context)),
            ),
          ),
        ),
      );
    }
    return ListView(children: children);
  }
}

class _RowData {
  _RowData({
    required this.convId,
    required this.title,
    required this.color,
    required this.onTap,
    required this.fallbackSubtitle,
    this.icon,
    this.initials,
    this.conv,
    this.last,
  });

  final String convId;
  final String title;
  final Color color;
  final VoidCallback onTap;
  final String fallbackSubtitle;
  final IconData? icon;
  final String? initials;
  final Conversation? conv;
  final Message? last;
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.icon,
    this.initials,
    this.time = '',
    this.unread = 0,
    this.outgoingStatus,
    this.selected = false,
    this.pinned = false,
    this.muted = false,
    this.onLongPress,
  });

  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final IconData? icon;
  final String? initials;
  final String time;
  final int unread;
  final MessageStatus? outgoingStatus;
  final bool selected;
  final bool pinned;
  final bool muted;
  final VoidCallback? onLongPress;

  IconData? _statusIcon() {
    switch (outgoingStatus) {
      case null:
        return null;
      case MessageStatus.read:
        return Icons.done_all;
      case MessageStatus.failed:
        return Icons.error_outline;
      default:
        return Icons.done;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusIcon = _statusIcon();
    return ListTile(
      selected: selected,
      selectedTileColor: ShadowTheme.cardOf(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: color,
        child: icon != null
            ? Icon(icon, color: Colors.white)
            : Text(
                initials ?? '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          if (pinned)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(
                Icons.push_pin,
                size: 13,
                color: ShadowTheme.mutedOf(context),
              ),
            ),
          if (muted)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(
                Icons.notifications_off_outlined,
                size: 14,
                color: ShadowTheme.mutedOf(context),
              ),
            ),
          if (statusIcon != null) ...[
            Icon(
              statusIcon,
              size: 15,
              color: outgoingStatus == MessageStatus.read
                  ? Theme.of(context).colorScheme.primary
                  : ShadowTheme.mutedOf(context),
            ),
            const SizedBox(width: 3),
          ],
          if (time.isNotEmpty)
            Text(
              time,
              style: TextStyle(
                color: ShadowTheme.mutedOf(context),
                fontSize: 12,
              ),
            ),
        ],
      ),
      subtitle: Row(
        children: [
          Expanded(
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: ShadowTheme.mutedOf(context), fontSize: 14),
            ),
          ),
          if (unread > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: muted
                    ? ShadowTheme.mutedOf(context)
                    : ShadowTheme.purple,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
