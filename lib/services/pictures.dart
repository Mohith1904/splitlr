import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import '../ui/kit.dart';

class Picture {
  const Picture(this.bytes, this.path);
  final Uint8List bytes;

  /// File path on Android; a temporary web address in a browser.
  final String path;
}

/// Asks for a photo from the camera or the gallery.
Future<Picture?> choosePicture(BuildContext context, {String title = 'Add a photo'}) async {
  var source = ImageSource.gallery;
  if (!kIsWeb) {
    final picked = await pickOne<ImageSource>(
      context,
      title: title,
      options: const [(ImageSource.camera, 'Camera'), (ImageSource.gallery, 'Gallery')],
      leading: (s) => IconBadge(s == ImageSource.camera ? LucideIcons.camera : LucideIcons.image, size: 36),
    );
    if (picked == null) return null;
    source = picked;
  }
  // Android's own picker, so the app only ever sees the photo that was chosen.
  if (ImagePickerPlatform.instance case final ImagePickerAndroid android) android.useAndroidPhotoPicker = true;
  try {
    final file = await ImagePicker().pickImage(source: source, maxWidth: 2400, maxHeight: 2400, imageQuality: 90);
    return file == null ? null : Picture(await file.readAsBytes(), file.path);
  } on Object {
    toast(
      source == ImageSource.camera
          ? "Couldn't take a photo. Try the gallery."
          : "Couldn't open that photo. Try another one.",
    );
    return null;
  }
}
