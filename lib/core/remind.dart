import 'dates.dart';
import 'interest.dart';
import 'money.dart';

String _day(DateTime d) => '${d.day} ${months[d.month - 1]}';

/// A polite message asking for money back. Always shown for editing first;
/// the app never sends anything on its own.
String reminderText({
  required String name,
  required int amount,
  required String currency,
  String? reason,
  DateTime? since,
  String? upiId,
  int interest = 0,
  Terms? terms,

  /// What is owed in other currencies as well.
  Map<String, int> also = const {},

  /// Where they can see it, if they aren't on Splitlr yet.
  String? link,
}) {
  final first = name.trim().split(RegExp(r'\s+')).first;
  final why = reason?.trim() ?? '';
  final about = [
    'the ${[formatMoney(amount, currency), for (final e in also.entries) formatMoney(e.value, e.key)].join(' and ')}',
    if (why.isNotEmpty) 'for ${_startsLower(why)}',
    if (since != null) 'from ${_day(since)}',
    if (interest > 0) 'and ${formatMoney(interest, currency)} interest so far',
  ].join(' ');
  final free = terms != null && !terms.overOn(today())
      ? " It's free until ${shortDay(terms.freeUntil)}, after that ${terms.rateText}."
      : '';
  return 'Hi $first, a small reminder about $about.$free'
      '${upiId == null || upiId.isEmpty ? '' : ' You can send it to $upiId.'} Thank you!'
      '${link == null ? '' : '\n\nYou can see it here: $link'}';
}

/// Tells someone who isn't on Splitlr yet what you share there, with a link that lets them in.
/// The [amount] is positive if they owe it. For editing first, like the reminder.
String inviteText({
  required String name,
  required String link,
  String? group,
  int amount = 0,
  String currency = 'INR',
  String? reason,
}) {
  final first = name.trim().split(RegExp(r'\s+')).first;
  final why = reason == null || reason.trim().isEmpty ? '' : ' for ${_startsLower(reason.trim())}';
  final money = '${formatMoney(amount.abs(), currency)}$why';
  final what = group != null
      ? 'I added you to $group on Splitlr. Here you can see the bills and your part'
      : amount > 0
      ? 'I added $money on Splitlr, which is your part. You can see it here'
      : amount < 0
      ? 'I owe you $money. I keep it on Splitlr, and you can see it here'
      : 'I keep what we share on Splitlr. You can see it here';
  return 'Hi $first, $what: $link';
}

/// `Bike repair` reads as `bike repair` mid-sentence, but `UPI` and `iPhone`
/// stay as they are.
String _startsLower(String s) {
  if (s.length > 1 && s[1] == s[1].toLowerCase()) return s[0].toLowerCase() + s.substring(1);
  return s;
}

/// Digits only, with the country code. A plain 10-digit number is Indian.
String whatsAppNumber(String phone) {
  var d = phone.replaceAll(RegExp(r'\D'), '');
  if (phone.trim().startsWith('+')) return d;
  if (d.startsWith('00')) return d.substring(2);
  if (d.startsWith('0')) d = d.substring(1);
  return d.length == 10 ? '91$d' : d;
}

/// Whether two numbers are the same one, however they were written. The last ten
/// digits decide, so it doesn't matter if one has a country code. Some countries have
/// shorter numbers, and there one has to end like the other.
bool samePhone(String? a, String? b) {
  String end(String? phone) {
    final d = (phone ?? '').replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp('^0+'), '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  final x = end(a), y = end(b);
  if (x.length < 8 || y.length < 8) return x.isNotEmpty && x == y;
  return x.endsWith(y) || y.endsWith(x);
}

/// Opens a chat with the message typed in, or lets you choose who gets it when
/// there's no number.
Uri whatsAppLink(String text, {String? phone}) =>
    Uri.parse('https://wa.me/${phone == null ? '' : whatsAppNumber(phone)}?text=${Uri.encodeComponent(text)}');

/// `3 days late`, `Due today`, `Due in 4 days`
String dueText(DateTime due, {DateTime? now}) => switch (daysBetween(now ?? today(), due)) {
  -1 => '1 day late',
  0 => 'Due today',
  1 => 'Due tomorrow',
  final d when d < 0 => '${-d} days late',
  final d when d <= 30 => 'Due in $d days',
  _ => 'Due ${friendlyDay(due, now: now)}',
};
