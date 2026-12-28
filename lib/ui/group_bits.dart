import '../app/state.dart';
import '../core/balances.dart' show poolId;
import '../core/money.dart';
import '../data/models.dart';
import 'kit.dart';

IconData groupIcon(GroupKind k) => switch (k) {
  GroupKind.trip => LucideIcons.plane,
  GroupKind.home => LucideIcons.house,
  GroupKind.couple => LucideIcons.heart,
  GroupKind.event => LucideIcons.partyPopper,
  GroupKind.direct => LucideIcons.user,
  GroupKind.other => LucideIcons.usersRound,
};

/// `Ravi, Priya and 2 more`
String nameList(Iterable<String> names, {int show = 3}) {
  final n = names.toList();
  if (n.isEmpty) return '';
  if (n.length == 1) return n.first;
  if (n.length <= show) return '${n.take(n.length - 1).join(', ')} and ${n.last}';
  return '${n.take(show - 1).join(', ')} and ${n.length - show + 1} more';
}

class GroupRow extends ConsumerWidget {
  const GroupRow(this.group, {super.key});
  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(bookProvider(group.id));
    final uid = ref.watch(meProvider).uid;
    final others = group.active.where((m) => m.uid != uid).map((m) => m.name.split(' ').first);
    return RowTile(
      leading: IconBadge(groupIcon(group.kind)),
      title: group.name,
      subtitle: others.isEmpty ? 'Only you so far' : nameList(others),
      trailing: book == null || book.entries.isEmpty
          ? null
          : Owed(book.mine, group.currency, positive: 'you get', negative: 'you owe'),
      onTap: () => context.push('/groups/${group.id}'),
    );
  }
}

/// Someone who typed the group's ID and wants in.
class RequestCard extends ConsumerWidget {
  const RequestCard({super.key, required this.group, required this.request});
  final Group group;
  final JoinRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final open = group.active.where((m) => !m.joined).toList();
    Future<void> accept() async {
      String? as;
      if (open.isNotEmpty) {
        final picked = await pickOne<String>(
          context,
          title: 'Which one is ${request.name}?',
          options: [for (final m in open) (m.id, m.name), ('', 'Someone new')],
          leading: (id) => id.isEmpty
              ? Semantics(label: 'None of these', child: const IconBadge(LucideIcons.userPlus, size: 34))
              : Avatar(group.nameOf(id), size: 34, ghost: true),
        );
        if (picked == null) return;
        as = picked.isEmpty ? null : picked;
      }
      await ref.read(ledgerProvider).acceptRequest(group, request, as: as);
      toast('${request.name} is in ${group.name}');
    }

    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(request.name, photoUrl: request.photoUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: request.name, style: Type.strong),
                      TextSpan(
                        text: ' wants to join ',
                        style: Type.body.copyWith(color: c.muted),
                      ),
                      TextSpan(text: group.name, style: Type.strong),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => attempt(() => ref.read(ledgerProvider).declineRequest(group, request)),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: beside.copyWith(minimumSize: const WidgetStatePropertyAll(Size(64, 46))),
                  onPressed: () => attempt(accept),
                  child: const Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Who paid, to put before the amount: `You`, `Ravi` or `3 people`.
String paidBy(Group g, Map<String, int> paid, String? meId) {
  if (paid.length == 1) {
    final id = paid.keys.first;
    if (id == meId) return 'You';
    return id == poolId ? g.nameOf(id) : g.nameOf(id).split(' ').first;
  }
  return '${paid.length} people';
}

String shortMoney(int minor, String currency) => formatMoney(minor, currency);
