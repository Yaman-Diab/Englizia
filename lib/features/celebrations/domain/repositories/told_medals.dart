/// The highest medal of each kind already celebrated on this phone, by the
/// kind's key. The server doesn't say when a medal was won.
abstract interface class ToldMedals {
  /// Null until the first lesson's end looks.
  Map<String, int>? get told;

  Future<void> keep(Map<String, int> told);
}
