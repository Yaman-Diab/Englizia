/// How the account shows it is its owner's before a change to it (the
/// backend's notes N-13, B-38 and N-33): its deletion, a way in linked or
/// unlinked, a password added. One way only.
///
/// None is `Equatable` nor prints what it holds: a proof is never logged,
/// compared or kept in a state.
sealed class AccountProof {
  const AccountProof();
}

final class PasswordProof extends AccountProof {
  const PasswordProof(this.password);

  final String password;
}

/// A Google ID token made just now, by signing in to Google again: the
/// server refuses one older than a few minutes.
final class GoogleProof extends AccountProof {
  const GoogleProof(this.idToken);

  final String idToken;
}

/// The code sent to the account's own email to confirm (N-33).
final class EmailCodeProof extends AccountProof {
  const EmailCodeProof(this.code);

  final String code;
}

/// A Telegram request whose number was shared: its secret, to confirm with
/// or to link the number (N-33). It lives in memory only.
final class TelegramProof extends AccountProof {
  const TelegramProof(this.secret);

  final String secret;
}

/// A guest's: there is nothing to confirm with.
final class NoProof extends AccountProof {
  const NoProof();
}
