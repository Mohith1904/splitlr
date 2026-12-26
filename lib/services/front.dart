/// How much of its film the page in front of the app shows.
enum Film {
  /// All of it.
  whole,

  /// Its end: the coin that becomes the logo.
  short,

  /// Only the logo that it ends with.
  logo,
}

/// The page in front of the app: web/film.js on the website, lib/ui/phone_start.dart on
/// phones. A film plays on it, or only the logo moves, while the app gets ready behind it.
/// Then it's cut open.
abstract interface class Front {
  /// Whether it's there.
  bool get up;

  /// Whether it has shown all it has, and only waits for the app.
  bool get over;

  void play(Film film);

  /// Keeps it closed until [open], however long its film is over.
  void hold();

  /// Lets it open once its film is over. Done at the moment it does.
  Future<void> open();

  /// Done once it's open, which is at once if nothing is in front.
  Future<void> get opened;
}
