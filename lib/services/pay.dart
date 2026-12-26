/// The payment apps on this phone. A browser doesn't tell which there are.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../dev/examples.dart';
import 'page.dart';

const _pay = MethodChannel('splitlr/pay'), _files = MethodChannel('splitlr/files');

class PayApp {
  const PayApp(this.id, this.name, {this.icon});
  final String id, name;

  /// As it looks on the phone. The examples have none.
  final Uint8List? icon;
}

bool get _onAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Whether they can be opened from here. Everywhere else a phone has to scan a code.
bool get hasPayApps => _onAndroid || inPhoneFrame;

/// The ones most people have come first. The rest is there in the order of the phone.
const _usual = [
  'com.google.android.apps.nbu.paisa.user',
  'com.phonepe.app',
  'net.one97.paytm',
  'in.org.npci.upiapp',
  'com.dreamplug.androidapp',
  'in.amazon.mShop.android.shopping',
];

/// Every app that can pay by UPI, with [last] in front, the one that was used before.
Future<List<PayApp>> payApps({String? last}) async {
  final rows = inPhoneFrame
      ? examplePayApps
      : [
          for (final row
              in await _pay.invokeListMethod<Map<Object?, Object?>>('apps') ?? const <Map<Object?, Object?>>[])
            PayApp(row['id']! as String, row['name']! as String, icon: row['icon'] as Uint8List?),
        ];
  int place(PayApp a) {
    final at = _usual.indexOf(a.id);
    return a.id == last
        ? -1
        : at < 0
        ? _usual.length
        : at;
  }

  final out = [...rows];
  mergeSort(out, compare: (a, b) => place(a).compareTo(place(b)));
  return out;
}

/// Opens one of them where it starts. [words] stay on the screen for a moment, over the app
/// that has opened. False if it's gone from the phone.
Future<bool> openPayApp(PayApp app, {required String words}) async {
  if (inPhoneFrame) return true;
  return await _pay.invokeMethod<bool>('open', {'app': app.id, 'words': words}) ?? false;
}

/// Puts a picture among the photos of this phone. False where that takes a permission.
Future<bool> savePicture(String name, Uint8List bytes) async =>
    _onAndroid && (await _files.invokeMethod<bool>('savePicture', {'name': name, 'bytes': bytes}) ?? false);
