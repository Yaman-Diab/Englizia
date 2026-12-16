import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';

/// The learner's word bank. It is kept on the phone, so «تدرّب» opens and a
/// review runs without a connection; answers and deletions wait there until
/// they reach the server, with ids that make sending them twice harmless.
abstract interface class PracticeRepository {
  /// The server's bank, or the phone's when there is no connection. [kids]
  /// asks for the words of the kids' tracks alone; without it the bank is the
  /// account's whole one.
  Future<Result<WordBank>> getBank({bool kids = false});

  /// The bank as last kept, with what was done since; none when the one kept
  /// is the other of the two.
  WordBank? keptBank({bool kids = false});

  /// «عرفتها» or «لم أعرفها»: the word moves at once, and the answer goes when
  /// it can. Returns the word where it now stands.
  Future<BankWord> answer(BankWord word, {required bool known});

  /// «احذف من بنك الكلمات».
  Future<void> remove(BankWord word);

  /// Sends what is waiting. Never fails.
  Future<void> sendPending();

  /// Lessons were completed: a child's bank kept on the phone is read again,
  /// as the server adds a vocabulary lesson's words when it ends. Never fails.
  Future<void> lessonsCompleted();
}
