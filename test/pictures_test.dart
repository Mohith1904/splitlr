import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/core/categories.dart';
import 'package:splitlr/core/pictures.dart';
import 'package:splitlr/core/quick_add.dart';

/// The picture and the category a bill gets from what it's called.
void main() {
  test('everyday bills get the obvious picture', () {
    final wrong = <String>[];
    for (final (title, picture, category) in const [
      ('Pizza', 'pizza', 'food'),
      ('Chicken biryani', 'curry', 'food'),
      ('Masala dosa', 'flatbread', 'food'),
      ('Momos', 'dumpling', 'food'),
      ('Chai', 'tea', 'food'),
      ('Filter coffee', 'coffee', 'food'),
      ('Ice cream', 'icecream', 'food'),
      ('Milk', 'milk', 'groceries'),
      ('Paneer', 'cheese', 'groceries'),
      ('Onions', 'onion', 'groceries'),
      ('Uber to office', 'cab', 'transport'),
      ('auto to metro station', 'auto', 'transport'),
      ('Petrol', 'petrol', 'transport'),
      ('Fastag', 'road', 'transport'),
      ('Flight to Goa', 'flight', 'transport'),
      ('Rapido', 'bike', 'transport'),
      ('OYO', 'hotel', 'stay'),
      ('House rent', 'rent', 'home'),
      ('Plumber', 'plunger', 'home'),
      ('Maid', 'clean', 'home'),
      ('Wifi', 'wifi', 'bills'),
      ('Current bill', 'power', 'bills'),
      ('Jio recharge', 'phone', 'bills'),
      ('Gas cylinder', 'gas', 'bills'),
      ('Water can', 'water', 'bills'),
      ('Shoes', 'shoes', 'shopping'),
      ('Movie tickets', 'movie', 'fun'),
      ('Bowling', 'bowling', 'fun'),
      ('Cricket turf', 'cricket', 'fun'),
      ('Haircut', 'haircut', 'health'),
      ('Gym', 'gym', 'health'),
      ('Dentist', 'dentist', 'health'),
      ('Birthday cake', 'cake', 'gifts'),
      ('Diwali diyas', 'diya', 'gifts'),
      ('Dog food', 'dog', 'family'),
      ('Diapers', 'babybottle', 'family'),
      ('Passport renewal', 'passport', 'money'),
      ('Personal loan EMI', 'bank', 'money'),
    ]) {
      final look = lookAt(title);
      if (look == null || !look.pictures.contains(picture) || look.category != category) {
        wrong.add('$title: ${look?.target} in ${look?.category}, not $picture in $category');
      }
    }
    expect(wrong, isEmpty);
  });

  test('what it is counts more than where, who for or with whom', () {
    expect(lookAt('Cab to the airport')!.target, 'cab');
    expect(lookAt('Dinner at the hotel')!.category, 'food');
    expect(lookAt('Bus tickets')!.target, 'bus');
    expect(lookAt('Gift for the wedding')!.category, 'gifts');
    expect(lookAt('Petrol for the bike')!.target, 'petrol');
  });

  test('words that mislead are read together', () {
    expect(lookAt('Water park')!.category, 'fun');
    expect(lookAt('Power bank')!.category, 'shopping');
    expect(lookAt('Bed sheets')!.category, isNot('stay'));
    expect(lookAt('Hotel food')!.category, 'food');
  });

  test('Indian scripts are read by their sound, English words in them too', () {
    for (final (title, picture) in const [
      ('ऑटो स्टेशन तक', 'auto'),
      ('पिज़्ज़ा', 'pizza'),
      ('बर्गर', 'burger'),
      ('डीज़ल', 'petrol'),
      ('बिजली का बिल', 'power'),
      ('जन्मदिन का केक', 'cake'),
      ('आइसक्रीम', 'icecream'),
      ('मूवी टिकट', 'movie'),
      ('প্লাম্বার', 'plunger'),
      ('পেট্রোল', 'petrol'),
      ('ਕੇਕ', 'cake'),
      ('કેક', 'cake'),
      ('ஆட்டோ', 'auto'),
      ('பீட்சா', 'pizza'),
      ('బర్గర్', 'burger'),
      ('పిజ్జా', 'pizza'),
      ('ಪೆಟ್ರೋಲ್', 'petrol'),
      ('ഓട്ടോ', 'auto'),
    ]) {
      expect(lookAt(title)?.pictures, contains(picture), reason: title);
    }
    // Names and places aren't forced into something.
    for (final name in ['रमेश', 'सीता', 'మీనా', 'கவிதா', 'হায়দ্রাবাদ']) {
      expect(lookAt(name), isNull, reason: name);
    }
  });

  test('people type fast', () {
    expect(lookAt('biriyani')!.target, lookAt('biryani')!.target);
    expect(lookAt('PIZZZA')!.target, 'pizza');
    expect(lookAt('petorl')!.target, 'petrol');
    expect(lookAt('brkfst')!.category, 'food');
    expect(lookAt('movietickets')!.category, 'fun');
    expect(lookAt('autofare')!.target, 'auto');
    expect(lookAt('d mart')!.category, 'groceries');
    expect(lookAt('dinner1200')!.category, 'food');
    expect(lookAt('🍕 night')!.target, 'pizza');
    expect(lookAt('Crème brûlée')?.category, anyOf(isNull, 'food'));
  });

  test('nothing is made up', () {
    for (final t in ['', '   ', '1200', 'Ramesh', 'misc', 'xyz', '?!']) {
      final look = lookAt(t);
      expect(look == null || look.category == 'other', isTrue, reason: t);
    }
    expect(billPicture('Ramesh', 'other'), 'other');
  });

  test('two dinners look different, and each keeps its look', () {
    final seen = {for (var i = 0; i < 40; i++) billPicture('Dinner', 'food', seed: 'bill$i')};
    expect(seen.length, greaterThan(4));
    expect(billPicture('Dinner', 'food', seed: 'b7'), billPicture('Dinner', 'food', seed: 'b7'));
    // The category someone chose decides over the words.
    expect(categoryOfPicture(billPicture('Pizza', 'gifts', seed: 'x')), 'gifts');
  });

  test('the last few pictures are not taken again while there are others', () {
    final meals = lookAt('Dinner')!.pictures;
    for (var i = 0; i < 30; i++) {
      expect(meals.take(5), isNot(contains(oneOf(meals, 's$i', avoid: meals.take(5)))));
    }
    expect(oneOf(['pizza'], 's', avoid: ['pizza']), 'pizza');
  });

  test('what was chosen by hand comes first, whatever the words say', () {
    const taught = {'sri sai krishna': 'milk', 'dinner': 'pizza'};
    expect(lookAt('Sri Sai Krishna', taught: taught)!.target, 'milk');
    expect(lookAt('SRI SAI KRISHNA, 12 dec', taught: taught)!.category, 'groceries');
    expect(lookAt('Dinner', taught: taught)!.target, 'pizza');
    expect(lookAt('Dinner', taught: const {'dinner': 'gone'})!.category, 'food');
    expect(billKey('  Café  Noir! 23/12 '), 'cafe noir');
  });

  test('searching finds pictures by what they stand for', () {
    expect(findPictures('biryani'), contains('curry'));
    expect(findPictures('petr'), contains('petrol'));
    expect(findPictures('foot'), contains('game'));
    expect(findPictures(''), isEmpty);
  });

  test('every picture is there, in one category, and every word leads to one', () {
    final all = [for (final l in picturesByCategory.values) ...l];
    expect(all.toSet().length, all.length);
    expect(picturesByCategory.keys, [for (final c in Category.all) c.id]);
    final files = {for (final f in Directory('assets/art/bills').listSync()) f.uri.pathSegments.last};
    expect([
      for (final id in all)
        if (!files.contains('$id.webp')) id,
    ], isEmpty);
    expect([
      for (final f in files)
        if (f.endsWith('.webp') && !all.contains(f.replaceAll('.webp', ''))) f,
    ], isEmpty);
  });

  test('a name in quick add is still a name', () {
    expect(parseQuickAdd('dinner 1200 with Ravi and Priya')!.people.map((p) => p.name), ['Ravi', 'Priya']);
    expect(parseQuickAdd('biryani 900 with chai')!.people, isEmpty);
    expect(parseQuickAdd('uber 340')!.category!.id, 'transport');
  });

  test('it stays right often enough on titles written by people who never saw the words', () {
    var n = 0, right = 0;
    for (final f in Directory('tool/words/exam').listSync().whereType<File>()) {
      for (final x in (json.decode(f.readAsStringSync()) as List).cast<Map<String, Object?>>()) {
        n++;
        if ((x['c']! as List).contains(lookAt(x['t']! as String)?.category ?? 'other')) right++;
      }
    }
    expect(n, greaterThan(900));
    expect(right / n, greaterThan(0.9));
  });
}
