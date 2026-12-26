import 'package:splitlr/app/state.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/dev/demo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The sample data shows the same people and amounts as the designs.
void main() {
  test('the sample data adds up to what the designs show', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(await newDatabaseFactoryMemory().openDatabase('d.db'));
    await seedDemo(store, prefs, more: true);
    final app = ProviderContainer(
      overrides: [prefsProvider.overrideWithValue(prefs), localStoreProvider.overrideWithValue(store)],
    );
    addTearDown(app.dispose);
    app.listen(standingsProvider(Kind.all), (_, _) {});
    for (var i = 0; i < 100 && (app.read(loadingProvider) || app.read(privateBooksProvider).isEmpty); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    Standings show(Kind k) => app.read(standingsProvider(k));
    List<(String, int)> rows(List<Standing> l) => [for (final s in l) (s.name, s.total ~/ 100)];
    final all = show(Kind.all);
    expect(rows(all.owe), [('Kabir', -5980), ('Ravi', -5565), ('Meena', -1620)]);
    expect(rows(all.owed), [
      ('Arjun', 4446),
      ('Dev', 3500),
      ('Priya', 2111),
      ('Sana', 1200),
      ('Nisha', 640),
      ('Imran', 185),
      ('Tara', 50),
    ]);
    expect([for (final k in Kind.values) show(k).net / 100], [-1033, -4258, -1475, 4700]);
    expect(app.read(latestBillsProvider(Kind.all)).take(3).map((b) => b.$2.title), ['Breakfast', 'Groceries', 'Movie']);
  });
}
