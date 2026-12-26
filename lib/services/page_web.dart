import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'front.dart';

const Front front = _FilmPage();

/// Written in web/film.js, so that it's there before the app is. It keeps moving while
/// the app is busy, which nothing in the app can.
class _FilmPage implements Front {
  const _FilmPage();

  @override
  bool get up => _page?.up ?? false;

  @override
  bool get over => _page?.over ?? true;

  @override
  void play(Film film) => _page?.play(film.name);

  @override
  void hold() => _page?.hold();

  @override
  Future<void> open() async => _page?.open().toDart;

  @override
  Future<void> get opened async => _page?.opened().toDart;
}

@JS('splitlrFilm')
external _Script? get _page;

extension type _Script._(JSObject _) implements JSObject {
  external bool get up;
  external bool get over;
  external void play(String how);
  external void hold();
  external JSPromise<JSAny?> open();
  external JSPromise<JSAny?> opened();
}

/// The website has its page in front already, and keeps the time itself, in web/film.js.
void putInFront(Front? page) {}
Future<DateTime?> filmSeen() async => null;
Future<void> noteFilm() async {}

/// Milliseconds since the browser began with this page.
int get sinceStart => web.window.performance.now().round();

void reloadPage() => web.window.location.href = web.document.baseURI;

/// Whether this browser has a share menu. Many on computers don't.
bool get canShare {
  final browser = web.window.navigator;
  return browser.has('canShare') && browser.canShare(web.ShareData(text: 'Splitlr'));
}

/// Whether this is the phone on the preview page, seen on a computer. What only a real phone
/// has is shown there with examples.
bool get inPhoneFrame => const bool.fromEnvironment('PREVIEW') && web.window.name == 'splitlr-phone';
