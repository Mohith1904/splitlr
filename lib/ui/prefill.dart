import '../core/quick_add.dart';

/// What the expense or private-debt form should start with.
class Prefill {
  const Prefill({
    this.quick,
    this.title,
    this.picture,
    this.groupId,
    this.personKey,
    this.justMe = false,
    this.personId,
    this.kindName,
  });

  final QuickAdd? quick;

  /// What the bill is called, and the picture that was tapped for it.
  final String? title, picture;
  final String? groupId;

  /// A [Friend.key], when starting from the page of someone you share bills with.
  final String? personKey;

  /// The ID of someone in your own list, when starting from their page.
  final String? personId;

  /// Starting [LoanKind] by name.
  final String? kindName;
  final bool justMe;
}
