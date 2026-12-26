import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/problem.dart';

const _files = MethodChannel('splitlr/files');

class SaveProblem implements Problem {
  const SaveProblem();
  @override
  String get message => "Couldn't save the file there. Try another place.";
}

/// Saves a JSON file: a download in the browser, and Android's "Save as" screen
/// on a phone. False if the person backed out.
Future<bool> saveJsonFile(String name, String text) async {
  final bytes = utf8.encode(text);
  final file = XFile.fromData(bytes, name: name, mimeType: 'application/json');
  if (kIsWeb) {
    await file.saveTo(name);
    return true;
  }
  switch (await _files.invokeMethod<String>('saveAs', {'name': name, 'bytes': bytes})) {
    case 'saved':
      return true;
    case 'cancelled':
      return false;
    case 'unavailable':
      // This phone has no file manager, so hand it to another app instead.
      await SharePlus.instance.share(ShareParams(files: [file], fileNameOverrides: [name], subject: name));
      return true;
    default:
      throw const SaveProblem();
  }
}

/// Lets the person pick a file. Null if they don't.
Future<(String name, String text)?> openTextFile({required String label, required List<String> extensions}) async {
  final file = await openFile(
    acceptedTypeGroups: [
      // Android hides files whose type it doesn't recognise, so allow anything
      // there and check the contents instead.
      if (kIsWeb) XTypeGroup(label: label, extensions: extensions) else const XTypeGroup(label: 'Files'),
    ],
  );
  if (file == null) return null;
  return (file.name, utf8.decode(await file.readAsBytes(), allowMalformed: true));
}
