import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/contact.dart';
import '../../services/contact_service.dart';
import '../../services/group_service.dart';
import '../../services/identity_service.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});
  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _nameCtrl = TextEditingController();
  List<Contact> _contacts = [];
  final Set<String> _selected = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await context.read<ContactService>().all();
    setState(() => _contacts = c);
  }

  Future<void> _create() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final identityService = context.read<IdentityService>();
    final groupService = context.read<GroupService>();
    setState(() => _saving = true);
    final identity = await identityService.load();
    final group = await groupService.createGroup(
          name: name,
          ownerId: identity?.id ?? 'me',
          memberContactIds: _selected.toList(),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.pop(context, group);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tạo nhóm')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Tên nhóm'),
            ),
            const SizedBox(height: 12),
            const Text('Chọn thành viên:'),
            Expanded(
              child: ListView.builder(
                itemCount: _contacts.length,
                itemBuilder: (ctx, i) {
                  final c = _contacts[i];
                  return CheckboxListTile(
                    title: Text(c.displayName),
                    value: _selected.contains(c.id),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selected.add(c.id);
                        } else {
                          _selected.remove(c.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _create,
                child: Text(_saving ? 'Đang tạo...' : 'Tạo nhóm'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
