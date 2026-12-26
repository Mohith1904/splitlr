/// What only a browser page can do or lack. Android always has a share menu.
library;

export 'front.dart';
export 'page_io.dart' if (dart.library.js_interop) 'page_web.dart';
