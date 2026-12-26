/// What a bill was for. Which words point to which is worked out in
/// `pictures.dart`.
class Category {
  const Category(this.id, this.label);
  final String id;
  final String label;

  static const other = Category('other', 'Other');

  static const all = <Category>[
    Category('food', 'Food and drink'),
    Category('groceries', 'Groceries'),
    Category('transport', 'Transport'),
    Category('stay', 'Hotels and stays'),
    Category('home', 'Rent and home'),
    Category('bills', 'Bills'),
    Category('shopping', 'Shopping'),
    Category('fun', 'Entertainment'),
    Category('health', 'Health and care'),
    Category('gifts', 'Gifts and festivals'),
    Category('education', 'Study and work'),
    Category('family', 'Kids and pets'),
    Category('money', 'Fees and taxes'),
    other,
  ];

  static final _byId = {for (final c in all) c.id: c};

  static Category of(Object? id) => _byId[id] ?? other;
}
