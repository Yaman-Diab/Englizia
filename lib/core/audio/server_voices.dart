import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:path_provider/path_provider.dart';

/// The voices the server makes (N-39: a conversation's replies, its
/// suggestions, a scenario's sentences). They need the learner's sign-in, so
/// they are fetched with the app's own client, kept in a file for this run,
/// and played from there (contract §6).
///
/// Any failure leaves the sentence silent, as before N-39: its text is on the
/// screen. A server with no voice to give (`voice_line.unavailable`, or
/// `ai.monthly_budget`) is not asked again for a while; `voice_line.failed`
/// only loses that sentence.
final class ServerVoices {
  ServerVoices(
    this._dio, {
    required String host,
    Future<Directory> Function()? folder,
    this.firstSound = const Duration(seconds: 5),
    this.whole = const Duration(seconds: 25),
    this.quietFor = const Duration(minutes: 10),
  }) : _host = host,
       _folder = folder ?? _temporary;

  final Dio _dio;
  final String _host;
  final Future<Directory> Function() _folder;

  /// No sound by then: the sentence stays silent (contract §6.2). The server
  /// finishes it anyway, so a replay finds it.
  final Duration firstSound;

  /// The longest a whole sentence may take.
  final Duration whole;

  /// How long a server with no voices to give is left alone.
  final Duration quietFor;

  final _kept = <String, Uri>{};
  Stopwatch? _quiet;
  var _count = 0;

  static Future<Directory> _temporary() async =>
      Directory('${(await getTemporaryDirectory()).path}/voices');

  /// The server's voices only; every other clip plays as it is.
  bool owns(String url) =>
      _host.isNotEmpty &&
      url.startsWith('$_host/api/') &&
      url.contains('/voice');

  /// The voice at [url] as a file to play, or null when there is none.
  Future<Uri?> fetch(String url) async {
    if (_kept[url] case final file?) return file;
    if (_quiet case final quiet? when quiet.elapsed < quietFor) return null;
    _quiet = null;
    try {
      final response = await _dio
          .get<List<int>>(
            url,
            options: Options(
              responseType: ResponseType.bytes,
              receiveTimeout: firstSound,
              headers: {'Accept': 'audio/ogg'},
            ),
          )
          .timeout(whole);
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) return null;
      final folder = await _folder();
      await folder.create(recursive: true);
      final file = File('${folder.path}/${_count++}.ogg');
      await file.writeAsBytes(bytes, flush: true);
      return _kept[url] = file.uri;
    } on DioException catch (error) {
      final code = _codeOf(error.response?.data);
      if (code == 'voice_line.unavailable' || code == 'ai.monthly_budget') {
        _quiet = Stopwatch()..start();
      }
      AppLogger.debug('A voice did not come: ${code ?? error.type}');
      return null;
    } on Object catch (error) {
      AppLogger.debug('A voice did not come: $error');
      return null;
    }
  }

  /// The error's `error.code`, from the bytes of its JSON.
  static String? _codeOf(Object? data) {
    try {
      final json = jsonDecode(switch (data) {
        final List<int> bytes => utf8.decode(bytes),
        final String text => text,
        _ => '',
      });
      return switch (json) {
        {'error': {'code': final String code}} => code,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}
