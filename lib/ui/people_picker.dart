import '../app/state.dart';
import '../core/numbers.dart';
import '../core/remind.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import '../services/contacts.dart';
import 'contact_list.dart';
import 'group_bits.dart' show nameList;
import 'kit.dart';
import 'number_page.dart';

/// Someone chosen for a group or expense: a saved contact, a friend someone
/// else added, or just a new name.
class Picked {
  const Picked(this.name, {this.person, this.uid, this.phone});
  final String name;
  final Person? person;

  /// Their account, when known but not in your contacts yet.
  final String? uid;

  /// Their number, if they came from the phone's contacts. It's only for you: whatever goes
  /// into a group can be read by everyone in it.
  final String? phone;

  bool same(Picked o) => person != null || o.person != null
      ? person?.id == o.person?.id
      : uid != null || o.uid != null
      ? uid == o.uid
      : phone != null && o.phone != null
      ? samePhone(phone, o.phone)
      : name.toLowerCase() == o.name.toLowerCase();

  /// The contact behind this, made now if there is none. A number that is there already
  /// stays as it is.
  Future<Person> save(Ledger ledger) async {
    final known = person;
    if (known == null) return ledger.addPerson(name, uid: uid, phone: phone);
    if (phone != null && known.phone == null) await ledger.editPerson(known, phone: phone);
    return known;
  }

  /// Whether this is the person behind a group member's name.
  bool isMember(Member m, String myUid) => person != null
      ? m.contactFor(myUid) == person!.id || (person!.uid != null && m.uid == person!.uid)
      : uid != null && m.uid == uid;
}

/// Somebody from the phone's contacts. The first time Android asks whether the app may read
/// them, and then it has a list of its own. Otherwise the phone shows its list, which there
/// is nothing to allow for.
Future<List<Picked>> pickFromPhone(WidgetRef ref, {bool several = false, List<Picked> chosen = const []}) async {
  final access = await contactsAccess();
  final own = access == ContactsAccess.granted || access == ContactsAccess.ask && await askForContacts();
  if (!ref.context.mounted) return const [];
  // Somebody may have been added since the last time.
  if (own) ref.invalidate(contactsProvider);
  final found = own ? await showContacts(ref.context, several: several) : await pickContacts(several: several);
  // The page may be gone by the time somebody was tapped.
  if (!ref.context.mounted) return const [];
  final out = <Picked>[];
  for (final c in found) {
    final p = fromContact(c, ref.read(peopleProvider), [...chosen, ...out], ref.read(friendsProvider));
    if (!out.any(p.same)) out.add(p);
  }
  return out;
}

/// The way there from the end of a box for a name.
class ContactsButton extends StatelessWidget {
  const ContactsButton(this.onPressed, {super.key});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) =>
      IconButton(icon: const Icon(LucideIcons.contact), tooltip: 'From your contacts', onPressed: onPressed);
}

/// Asks for one person in a sheet: a name to type, which finds the ones you know, or
/// someone from the phone's contacts.
///
/// With [number] it can be typed as well, for those who aren't in the contacts of this phone,
/// or on a computer.
Future<Picked?> askPerson(BuildContext context, {required String title, required String action, bool number = false}) =>
    showSheet<Picked>(context, (_) => _PersonAsk(title, action, number));

class _PersonAsk extends ConsumerStatefulWidget {
  const _PersonAsk(this.title, this.action, this.number);
  final String title, action;
  final bool number;

  @override
  ConsumerState<_PersonAsk> createState() => _PersonAskState();
}

class _PersonAskState extends ConsumerState<_PersonAsk> {
  final _name = TextEditingController(), _number = TextEditingController();
  String? _wrong;

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  void _done() {
    final typed = _number.text.trim();
    setState(() => _wrong = typed.isEmpty ? null : numberProblem(typed));
    if (_wrong != null) return;
    if (PeopleField.read(ref, _name.text) case final p?) {
      Navigator.pop(context, typed.isEmpty ? p : Picked(p.name, person: p.person, uid: p.uid, phone: typed));
    }
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    title: widget.title,
    footer: ListenableBuilder(
      listenable: _name,
      builder: (_, _) => FilledButton(onPressed: _name.text.trim().isEmpty ? null : _done, child: Text(widget.action)),
    ),
    children: [
      const SizedBox(height: 6),
      PeopleField(
        controller: _name,
        picked: const [],
        single: true,
        autofocus: true,
        label: 'Name',
        helper: widget.number ? null : "They don't need the app",
        // Everyone else is in sight behind this sheet.
        quiet: true,
        onChanged: (p) => Navigator.pop(context, p.single),
      ),
      if (widget.number) ...[
        const SizedBox(height: 12),
        NumberField(
          controller: _number,
          error: _wrong,
          helper: 'So your bills reach them',
          onChanged: () => _wrong == null ? null : setState(() => _wrong = null),
        ),
      ],
    ],
  );
}

/// Chips for the people chosen so far, with a field to add more by name.
class PeopleField extends ConsumerStatefulWidget {
  const PeopleField({
    super.key,
    required this.picked,
    required this.onChanged,
    this.helper,
    this.hide = const {},
    this.single = false,
    this.autofocus = false,
    this.label = 'Add a name',
    this.said,
    this.controller,
    this.quiet = false,
  });

  final List<Picked> picked;
  final ValueChanged<List<Picked>> onChanged;
  final String? helper;

  /// Contact IDs that shouldn't be offered, such as people already in a group.
  final Set<String> hide;
  final bool single;
  final bool autofocus;
  final String label;

  /// The whole question, for a screen reader, when [label] is only a word of it.
  final String? said;

  /// Lets the form see a name that was typed but not added yet, so pressing
  /// Save doesn't lose it.
  final TextEditingController? controller;

  /// Offers the people you know only once something was typed.
  final bool quiet;

  /// Turns typed text into a person: a contact with that name, a friend somebody else
  /// added, or a new one.
  static Picked? read(WidgetRef ref, String text, {Set<String> hide = const {}}) {
    final name = text.trim();
    if (name.isEmpty) return null;
    bool same(String other) => other.toLowerCase() == name.toLowerCase();
    final match = ref.read(peopleProvider).where((p) => same(p.name) && !hide.contains(p.id)).firstOrNull;
    if (match != null) return Picked(match.name, person: match);
    final friend = ref
        .read(friendsProvider)
        .where((f) => f.person == null && f.uid != null && same(f.name) && !hide.contains(f.uid))
        .firstOrNull;
    if (friend != null) return Picked(friend.name, uid: friend.uid);
    // With their number, if there is only one of that name.
    final contacts = (ref.read(contactsProvider).value ?? const []).where((c) => same(c.name)).toList();
    return contacts.length == 1
        ? fromContact(contacts.single, ref.read(peopleProvider), const [], ref.read(friendsProvider))
        : Picked(name);
  }

  @override
  ConsumerState<PeopleField> createState() => _PeopleFieldState();
}

class _PeopleFieldState extends ConsumerState<PeopleField> {
  late final _text = widget.controller ?? TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    if (widget.controller == null) _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add(Picked p) {
    if (widget.picked.any(p.same)) return;
    _text.clear();
    widget.onChanged(widget.single ? [p] : [...widget.picked, p]);
    if (!widget.single) _focus.requestFocus();
    setState(() {});
  }

  void _submit() {
    final p = PeopleField.read(ref, _text.text, hide: widget.hide);
    if (p != null) _add(p);
  }

  Future<void> _fromPhone() async {
    final found = await pickFromPhone(ref, several: !widget.single, chosen: widget.picked);
    if (found.isEmpty || !mounted) return;
    final more = [
      for (final p in found)
        if (![p.person?.id, p.person?.uid, p.uid].any(widget.hide.contains) && !widget.picked.any(p.same)) p,
    ];
    if (more.isEmpty) {
      return toast('${nameList(found.map((p) => p.name))} ${found.length == 1 ? 'is' : 'are'} in already');
    }
    widget.onChanged(widget.single ? more : [...widget.picked, ...more]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final q = _text.text.trim().toLowerCase();
    final known =
        [
              for (final p in ref.watch(peopleProvider))
                if (!widget.hide.contains(p.id)) Picked(p.name, person: p),
              for (final f in ref.watch(friendsProvider))
                if (f.person == null && f.uid != null && !widget.hide.contains(f.uid)) Picked(f.name, uid: f.uid),
            ]
            .where((p) => !widget.picked.any(p.same) && (q.isEmpty ? !widget.quiet : p.name.toLowerCase().contains(q)))
            .take(8)
            .toList();
    // Then those from the phone, if the app may read them.
    final people = ref.watch(peopleProvider), friends = ref.watch(friendsProvider);
    final contacts = [
      if (q.length > 1)
        for (final c in findContacts(ref.watch(contactsProvider).value ?? const [], q))
          fromContact(c, people, widget.picked, friends),
    ].where((p) => p.person == null && p.uid == null && !widget.picked.any(p.same)).take(6).toList();
    final exact = [...known, ...contacts].any((p) => p.name.toLowerCase() == q);
    final showField = !widget.single || widget.picked.isEmpty;

    return NewFaces(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.picked.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in widget.picked)
                  quietChip(
                    context,
                    InputChip(
                      avatar: Avatar(p.name, size: 26),
                      label: Text(p.name),
                      labelStyle: Type.smallStrong.copyWith(color: c.ink),
                      deleteIcon: const TakeAway(),
                      deleteButtonTooltipMessage: 'Remove ${p.name}',
                      onDeleted: () => widget.onChanged([...widget.picked]..remove(p)),
                    ),
                  ),
              ],
            ),
            if (showField) const SizedBox(height: 10),
          ],
          if (showField) ...[
            TextField(
              controller: _text,
              focusNode: _focus,
              autofocus: widget.autofocus,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                label: Text(widget.label, semanticsLabel: widget.said, overflow: TextOverflow.ellipsis),
                helperText: widget.picked.isEmpty ? widget.helper : null,
                suffixIcon: q.isEmpty
                    ? (canPickContacts ? ContactsButton(_fromPhone) : null)
                    : IconButton(
                        icon: const Icon(LucideIcons.plus),
                        tooltip: 'Add ${_text.text.trim()}',
                        onPressed: _submit,
                      ),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
            if (known.isNotEmpty || contacts.isNotEmpty || (q.isNotEmpty && !exact)) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in known)
                    ActionChip(avatar: Avatar(p.name, size: 26), label: Text(p.name), onPressed: () => _add(p)),
                  for (final p in contacts)
                    ActionChip(
                      avatar: LetterFace(p.name, size: 26),
                      label: Text(p.name, semanticsLabel: '${p.name}, from your contacts'),
                      onPressed: () => _add(p),
                    ),
                  if (q.isNotEmpty && !exact)
                    ActionChip(
                      avatar: Icon(LucideIcons.userPlus, size: 17, color: c.ink),
                      label: Text(_text.text.trim(), semanticsLabel: 'Add ${_text.text.trim()}'),
                      onPressed: _submit,
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}
