import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Lets a new language's strings and its direction show in the same frame.
///
/// easy_localization's delegate is `async`: with the strings already read it
/// swaps them at once, but its answer comes after the frame, and until then
/// Flutter's [Localizations] keeps the old direction. This hands Flutter the
/// same object with no wait, from the second language on; the first is still
/// waited for, as its strings are not read yet.
final class SyncedStrings extends LocalizationsDelegate<dynamic> {
  late LocalizationsDelegate<dynamic> _package;

  /// The package's one object, which it fills again for each language.
  Object? _strings;

  /// [delegates] as `context.localizationDelegates` gives them, the
  /// package's own first.
  List<LocalizationsDelegate<dynamic>> over(
    List<LocalizationsDelegate<dynamic>> delegates,
  ) {
    _package = delegates.first;
    return [this, ...delegates.skip(1)];
  }

  @override
  Type get type => _package.type;

  @override
  bool isSupported(Locale locale) => _package.isSupported(locale);

  @override
  Future<dynamic> load(Locale locale) {
    final loading = _package.load(locale);
    if (_strings case final strings?) return SynchronousFuture(strings);
    return loading.then<dynamic>((strings) => _strings = strings as Object);
  }

  @override
  bool shouldReload(SyncedStrings old) => false;
}
