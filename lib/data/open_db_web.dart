import 'package:sembast_web/sembast_web.dart';

// The app's first name. Renaming this would hide what people already saved in their browser.
Future<Database> openLocalDatabase() => databaseFactoryWeb.openDatabase('barabar');
