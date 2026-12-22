import 'package:englizia/core/network/etag_cache.dart';

/// Keeps the server's answers in memory, for the client's tests.
class MemoryEtagCache implements EtagCache {
  final kept = <String, TaggedBody>{};
  var clears = 0;

  @override
  Future<TaggedBody?> read(String key) async => kept[key];

  @override
  Future<void> write(String key, TaggedBody answer) async => kept[key] = answer;

  @override
  Future<void> clear() async {
    kept.clear();
    clears++;
  }
}
