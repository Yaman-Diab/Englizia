import 'dart:convert';

import 'package:cryptography/dart.dart';

/// [text] as a file's name: its SHA-256 in hex, so a folder says nothing of
/// what it holds.
String hashedName(String text) {
  final hash = const DartSha256().hashSync(utf8.encode(text));
  return [
    for (final byte in hash.bytes) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
}
