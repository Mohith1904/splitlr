import 'package:collection/collection.dart';

import '../app/state.dart';
import '../services/contacts.dart';
import 'kit.dart';

/// Everyone in the phone's contacts, once the app may read them. Empty until then. They
/// are only kept here, while the app is open.
final contactsProvider = FutureProvider<List<PhoneContact>>(
  (ref) async => await contactsAccess() == ContactsAccess.granted ? allContacts() : const [],
);

/// The contacts in a sheet of the app's own. Comes back with whoever was tapped.
Future<List<PhoneContact>> showContacts(BuildContext context, {required bool several}) async =>
    await showSheet<List<PhoneContact>>(context, (_) => ContactList(several: several)) ?? const [];

/// Finds people by the start of any part of their name, or by a piece of their number.
Iterable<PhoneContact> findContacts(List<PhoneContact> all, String typed) {
  final q = typed.trim().toLowerCase(), digits = q.replaceAll(RegExp(r'\D'), '');
  if (q.isEmpty) return all;
  return all.where((c) {
    final name = c.name.toLowerCase();
    return name.startsWith(q) ||
        name.contains(' $q') ||
        digits.length > 2 && (c.phone ?? '').replaceAll(RegExp(r'\D'), '').contains(digits);
  });
}

class ContactList extends ConsumerStatefulWidget {
  const ContactList({super.key, required this.several});
  final bool several;

  @override
  ConsumerState<ContactList> createState() => _ContactListState();
}

class _ContactListState extends ConsumerState<ContactList> {
  final _find = TextEditingController();
  final _chosen = <PhoneContact>[];

  @override
  void dispose() {
    _find.dispose();
    super.dispose();
  }

  void _tap(PhoneContact c) {
    if (!widget.several) return Navigator.pop(context, [c]);
    setState(() => _chosen.contains(c) ? _chosen.remove(c) : _chosen.add(c));
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(contactsProvider);
    final typed = _find.text.trim();
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(header: true, child: Text('Contacts', style: Type.heading)),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              controller: _find,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Name or number',
                prefixIcon: const Icon(LucideIcons.search, size: 20),
                suffixIcon: typed.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(LucideIcons.x, size: 19),
                        tooltip: 'Clear',
                        onPressed: () => setState(_find.clear),
                      ),
              ),
            ),
          ),
          Expanded(
            child: switch (all) {
              AsyncValue(value: final people?) => _list(people, typed),
              AsyncError() => const EmptyNote(title: "Couldn't read your contacts"),
              _ => const Loading(),
            },
          ),
          if (widget.several)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: FilledButton(
                onPressed: _chosen.isEmpty ? null : () => Navigator.pop(context, _chosen),
                child: Text(_chosen.length < 2 ? 'Add' : 'Add ${_chosen.length}'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _list(List<PhoneContact> contacts, String typed) {
    // Whoever was typed in here stays in sight, on top.
    final people = [..._chosen.where((c) => !contacts.contains(c)), ...contacts];
    final found = findContacts(people, typed).toList();
    // Somebody who isn't in there yet can be added right here.
    final name = typed.contains(RegExp(r'\p{L}', unicode: true)) ? typed : null;
    final fresh = name != null && !found.any((c) => c.name.toLowerCase() == name.toLowerCase());
    if (found.isEmpty && !fresh) return const EmptyNote(title: 'Nobody found');
    final names = people.map((c) => c.name.toLowerCase()).fold(<String, int>{}, (all, n) {
      return all..update(n, (v) => v + 1, ifAbsent: () => 1);
    });
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 14),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: found.length + (fresh ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == found.length) {
          return _Row(
            name!,
            sign: const LetterFace(null, size: 42),
            said: 'Add $name',
            onTap: () {
              _find.clear();
              _tap(PhoneContact(name));
            },
          );
        }
        final c = found[i], label = c.name.isEmpty ? c.phone! : c.name;
        final who = fromContact(c, ref.watch(peopleProvider), const [], ref.watch(friendsProvider));
        return _Row(
          label,
          // Whoever you know already has their own face.
          sign: who.person != null || who.uid != null ? Avatar(who.name, size: 42) : LetterFace(label, size: 42),
          // Only needed to tell two of them apart.
          number: (names[c.name.toLowerCase()] ?? 0) > 1 ? c.phone : null,
          on: widget.several ? _chosen.contains(c) : null,
          onTap: () => _tap(c),
        );
      },
    );
  }
}

/// The first letter of somebody who has no face here yet, or a plus for somebody new.
class LetterFace extends StatelessWidget {
  const LetterFace(this.name, {super.key, required this.size});
  final String? name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c, first = name?.characters.firstOrNull;
    // Somebody saved without a name starts with a number.
    final letter = first != null && !RegExp(r'[\d+(]').hasMatch(first) ? first.toUpperCase() : null;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.pick, shape: BoxShape.circle),
        child: Center(
          child: letter == null
              ? Icon(name == null ? LucideIcons.plus : LucideIcons.user, size: size * 0.46, color: c.ink)
              : MediaQuery.withNoTextScaling(
                  child: Text(
                    letter,
                    style: Type.strong.copyWith(fontSize: size * 0.4, height: 1, color: c.ink),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.name, {required this.sign, required this.onTap, this.number, this.on, this.said});
  final String name;
  final Widget sign;
  final VoidCallback onTap;
  final String? number, said;

  /// Whether they are chosen, where several can be.
  final bool? on;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Said(
      selected: on,
      label: said ?? [name, ?number].join(', '),
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
          child: Row(
            children: [
              ExcludeSemantics(child: sign),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OneLine(name, style: Type.body.copyWith(color: c.ink)),
                    if (number != null) Text(number!, style: Type.small.copyWith(color: c.muted)),
                  ],
                ),
              ),
              if (on case final on?)
                AnimatedContainer(
                  duration: Motion.of(context),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: on ? c.ink : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(color: on ? c.ink : c.faint, width: 1.5),
                  ),
                  child: on ? Icon(LucideIcons.check, size: 15, color: c.onInk) : null,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
