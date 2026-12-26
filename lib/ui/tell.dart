/// Telling a friend what you share, without a service that costs money: a message with a link
/// in it that you send yourself.
library;

import '../app/state.dart';
import '../core/remind.dart';
import '../data/models.dart';
import 'invite.dart' show inviteLink;
import 'kit.dart';
import 'private_actions.dart' show messageSheet;

/// A link that lets someone straight in. Whoever has it isn't asked about, so it's only for
/// them. Null without an account or the internet.
Future<String?> linkInto(ProviderContainer app, Group g, {Duration wait = const Duration(seconds: 6)}) async {
  if (app.read(meProvider).guest) return null;
  try {
    return inviteLink(g.id, await app.read(ledgerProvider).inviteToken(g).timeout(wait));
  } on Object {
    return null;
  }
}

/// Whether to suggest telling them, after the first bill with someone who isn't here yet: what
/// to call them, or null. Only once for each friend, so it doesn't become a nuisance.
String? friendToTell(ProviderContainer app, Group g) {
  if (app.read(meProvider).guest || !g.isDirect) return null;
  final them = _other(app, g);
  if (them == null || them.joined) return null;
  final prefs = app.read(prefsProvider), told = prefs.getStringList(_told) ?? const [];
  if (told.contains(g.id)) return null;
  prefs.setStringList(_told, [...told, g.id]);
  return them.name.split(' ').first;
}

const _told = 'told';

Member? _other(ProviderContainer app, Group g) {
  final me = app.read(meProvider).uid;
  return g.active.where((m) => m.uid != me).firstOrNull;
}

/// Opens the message for [name], who was added to [group] but isn't on Splitlr yet. Takes the
/// app along because the page it was asked for on may be gone by now.
Future<void> tellFriend(
  BuildContext context,
  ProviderContainer app,
  Group group, {
  required String name,
  String? phone,
}) async {
  final link = await linkInto(app, group);
  if (!context.mounted) return;
  if (link == null) return toast("You're offline. Connect and try again.");
  final book = app.read(bookProvider(group.id));
  final bills = book?.entries.where((e) => e.isExpense).toList() ?? const [];
  await messageSheet(
    context,
    title: 'Invite ${name.split(' ').first}',
    phone: phone,
    // For when they're standing next to you.
    onCode: () => context.push('/groups/${group.id}/invite'),
    text: inviteText(
      name: name,
      link: link,
      group: group.isDirect ? null : group.name,
      // Between two people, what you get is what they owe.
      amount: group.isDirect ? book?.mine ?? 0 : 0,
      currency: group.currency,
      reason: bills.length == 1 ? bills.single.title : null,
    ),
  );
}

/// The same for the friend a space for two is with.
Future<void> tellOther(BuildContext context, ProviderContainer app, String gid) async {
  final g = app.read(groupProvider(gid)), them = g == null ? null : _other(app, g);
  if (them == null) return;
  final id = them.contactFor(app.read(meProvider).uid);
  final person = id == null ? null : app.read(personProvider(id));
  await tellFriend(context, app, g!, name: person?.name ?? them.name, phone: person?.phone);
}
