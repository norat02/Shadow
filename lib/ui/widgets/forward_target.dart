import '../../models/contact.dart';
import '../../models/group.dart';

/// Target conversation for forwarding a message.
class ForwardTarget {
  const ForwardTarget({
    required this.convId,
    required this.title,
    required this.isGroup,
    required this.restricted,
    this.contact,
    this.group,
  });

  final String convId;
  final String title;
  final bool isGroup;
  final bool restricted;
  final Contact? contact;
  final Group? group;
}
