import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'front.dart';

final _running = Stopwatch()..start();

/// Milliseconds since the app began to run, which is when this was asked for first.
int get sinceStart => _running.elapsedMilliseconds;

void reloadPage() {}

bool get canShare => true;

/// Whether this is the phone on the preview page, seen on a computer.
bool get inPhoneFrame => false;

final Front front = _phone;
final _phone = _Phone();

/// On phones the page in front is a part of the app, which puts itself here while it's there.
void putInFront(Front? page) => _phone.page = page;

class _Phone implements Front {
  Front? page;

  @override
  bool get up => page?.up ?? false;

  @override
  bool get over => page?.over ?? true;

  @override
  void play(Film film) => page?.play(film);

  @override
  void hold() => page?.hold();

  @override
  Future<void> open() async => page?.open();

  @override
  Future<void> get opened async => page?.opened;
}

/// When all of the film was last seen on this phone. It's kept with what Android calls the
/// cache, so clearing that or the app's data makes the next time the first time again.
Future<DateTime?> filmSeen() async {
  final note = await _note;
  return note.existsSync() ? note.lastModifiedSync() : null;
}

Future<void> noteFilm() async => (await _note).writeAsStringSync('');

Future<File> get _note async => File('${(await getTemporaryDirectory()).path}/film');
