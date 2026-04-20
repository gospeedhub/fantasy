/// User-facing account restriction after admin ban or suspension.
/// Built from `users/{uid}` before sign-out so the client can show details
/// without relying on post-sign-out Firestore reads.
enum AccountRestrictionKind { banned, suspended }

class AccountRestrictionDetails {
  const AccountRestrictionDetails._({
    required this.kind,
    required this.summaryMessage,
    this.suspendedOnDisplay,
    this.liftsOnDisplay,
    this.bannedOnDisplay,
    this.reason,
  });

  final AccountRestrictionKind kind;
  final String summaryMessage;

  /// Formatted dates (en-US long), or null if unknown.
  final String? suspendedOnDisplay;
  final String? liftsOnDisplay;
  final String? bannedOnDisplay;
  final String? reason;

  bool get isBanned => kind == AccountRestrictionKind.banned;
  bool get isSuspended => kind == AccountRestrictionKind.suspended;

  factory AccountRestrictionDetails.banned({
    required String summaryMessage,
    String? bannedOnDisplay,
    String? reason,
  }) {
    return AccountRestrictionDetails._(
      kind: AccountRestrictionKind.banned,
      summaryMessage: summaryMessage,
      bannedOnDisplay: bannedOnDisplay,
      reason: reason,
    );
  }

  factory AccountRestrictionDetails.suspended({
    required String summaryMessage,
    String? suspendedOnDisplay,
    String? liftsOnDisplay,
    String? reason,
  }) {
    return AccountRestrictionDetails._(
      kind: AccountRestrictionKind.suspended,
      summaryMessage: summaryMessage,
      suspendedOnDisplay: suspendedOnDisplay,
      liftsOnDisplay: liftsOnDisplay,
      reason: reason,
    );
  }
}
