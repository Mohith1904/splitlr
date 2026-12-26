import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Chrome on Android has one. It never opens for a page inside another page.
bool get canPick => _contacts != null && web.window.location.ancestorOrigins.length == 0;

Future<List<(String?, String?)>> pick({required bool several}) async {
  final found = await _contacts!.select(['name'.toJS, 'tel'.toJS].toJS, _Options(multiple: several)).toDart;
  return [for (final p in found.toDart) (_first(p.name), _first(p.tel))];
}

/// A browser never lets a page read all of them.
Future<String?> access() async => null;

Future<bool> ask() async => false;

Future<List<(String?, String?)>> all() async => const [];

String? _first(JSArray<JSString>? all) => all?.toDart.firstOrNull?.toDart;

@JS('navigator.contacts')
external _Contacts? get _contacts;

extension type _Contacts._(JSObject _) implements JSObject {
  external JSPromise<JSArray<_Person>> select(JSArray<JSString> fields, _Options options);
}

extension type _Options._(JSObject _) implements JSObject {
  external factory _Options({bool multiple});
}

/// Either can be missing: people choose there what they give away.
extension type _Person._(JSObject _) implements JSObject {
  external JSArray<JSString>? get name;
  external JSArray<JSString>? get tel;
}
