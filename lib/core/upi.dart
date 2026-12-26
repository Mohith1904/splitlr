/// The address inside a UPI QR code. Any UPI app can read it.
String upiLink({required String id, required String name, int amount = 0, String note = ''}) {
  String enc(String s) => Uri.encodeComponent(s);
  return [
    'upi://pay?pa=${enc(id).replaceAll('%40', '@')}',
    'pn=${enc(name)}',
    if (amount > 0) 'am=${(amount / 100).toStringAsFixed(2)}',
    'cu=INR',
    if (note.isNotEmpty) 'tn=${enc(note.length > 40 ? note.substring(0, 40) : note)}',
  ].join('&');
}

/// What to say about a UPI ID that can't be right. Leaving it empty is fine.
String? upiProblem(String s) => s.trim().isEmpty || isUpiId(s) ? null : 'A UPI ID looks like name@bank';

bool isUpiId(String s) => RegExp(r'^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z][a-zA-Z0-9]{1,63}$').hasMatch(s.trim());

/// A number the way payment apps look for people: ten digits. Null for one from outside
/// India, where there is no UPI.
String? upiNumber(String? phone) {
  final digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  final abroad = (phone ?? '').trimLeft().startsWith('+') && !digits.startsWith('91');
  return abroad ? null : RegExp(r'^(?:0{0,2}91|0)?([6-9]\d{9})$').firstMatch(digits)?[1];
}

/// `98765 43210`
String spacedNumber(String number) => '${number.substring(0, 5)} ${number.substring(5)}';
