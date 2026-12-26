/// People from the phone's contacts. Once the app may read them it has a list of its own.
/// Until then, or if somebody would rather not, the phone shows its list and the app only
/// hears who was tapped.
library;

import '../core/remind.dart';
import '../data/books.dart' show Friend;
import '../data/models.dart';
import '../dev/examples.dart';
import '../ui/people_picker.dart' show Picked;
import 'contacts_mobile.dart' if (dart.library.js_interop) 'contacts_web.dart' as phone;
import 'page.dart';

/// Someone who was tapped.
class PhoneContact {
  const PhoneContact(this.name, {this.phone});
  final String name;
  final String? phone;

  @override
  bool operator ==(Object other) => other is PhoneContact && other.name == name && other.phone == phone;

  @override
  int get hashCode => Object.hash(name, phone);
}

/// Whether there is a list to open. Of the browsers, only some on Android have one, such
/// as Chrome.
bool get canPickContacts => phone.canPick || inPhoneFrame;

enum ContactsAccess {
  /// The app may read them.
  granted,

  /// Nobody was asked yet.
  ask,

  /// Not here, or not wanted. Nobody is asked twice.
  none,
}

Future<ContactsAccess> contactsAccess() async {
  if (inPhoneFrame) return ContactsAccess.granted;
  if (!canPickContacts) return ContactsAccess.none;
  try {
    return ContactsAccess.values.asNameMap()[await phone.access()] ?? ContactsAccess.none;
  } on Object {
    return ContactsAccess.none;
  }
}

/// Android's own question. True if the app may read the contacts from now on.
Future<bool> askForContacts() async {
  try {
    return await phone.ask();
  } on Object {
    return false;
  }
}

/// Everyone in the contacts who has a number, in the order of the phone. They stay on this
/// phone: only who is chosen is saved, and only in your own list.
Future<List<PhoneContact>> allContacts() async => inPhoneFrame ? exampleContacts : _tidy(await phone.all());

List<PhoneContact> _tidy(List<(String?, String?)> found) => [
  for (final (name, number) in found)
    // In a browser people can keep back both, and then there is nobody to add.
    if (_clean(name) != null || _clean(number) != null) PhoneContact(_clean(name) ?? '', phone: _clean(number)),
];

/// Opens the list. Nobody comes back if it was closed or isn't there.
Future<List<PhoneContact>> pickContacts({bool several = false}) async {
  if (!canPickContacts) return const [];
  try {
    return _tidy(await phone.pick(several: several));
  } on Object {
    return const [];
  }
}

String? _clean(String? v) => v == null || v.trim().isEmpty ? null : v.trim();

/// Who that is here: whoever has the number, or else the name, or someone new. Two numbers
/// under one name are two people, so a name only counts where a number is missing, as it
/// always is for [friends] you only know from a group.
///
/// With several people, [chosen] are the ones before this one: a number that one of them
/// is about to get counts as theirs.
Picked fromContact(
  PhoneContact c,
  List<Person> people, [
  List<Picked> chosen = const [],
  List<Friend> friends = const [],
]) {
  final name = _nameOf(c);
  final known = [
    for (final p in people) Picked(p.name, person: p, phone: p.phone),
    for (final f in friends)
      if (f.person == null && f.uid != null) Picked(f.name, uid: f.uid),
  ];
  String? number(Picked k) => k.phone ?? chosen.where(k.same).firstOrNull?.phone;
  bool named(Picked k) => k.name.toLowerCase() == name?.toLowerCase();
  final theirs = known.where((k) => samePhone(number(k), c.phone));
  final who =
      theirs.where(named).firstOrNull ??
      theirs.firstOrNull ??
      known.where((k) => named(k) && (number(k) == null || c.phone == null)).firstOrNull;
  return Picked(who?.name ?? name ?? 'Someone', person: who?.person, uid: who?.uid, phone: c.phone);
}

/// Everyone in a group sees names, so there can't be a number in one, in whatever digits it
/// was written. The shortest ones, of a landline in the same town, have seven. A contact
/// without a name is called by its number, so here it has none.
String? _nameOf(PhoneContact c) {
  final number = RegExp(r'[\s+\p{P}\p{Cf}]*\p{Nd}(?:[\s\p{P}\p{Cf}]*\p{Nd}){6,}[)\p{Cf}]*', unicode: true);
  final name = c.name.replaceAll(number, '').trim();
  return name.contains(RegExp(r'[^\p{Nd}\s+\p{P}\p{Cf}]', unicode: true)) ? name : null;
}
