import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';

import 'exceptions/esc_pos_encoding_exception.dart';

/// Configures the character code table (`ESC t n`) and Dart string encoder
/// used when sending text to an ESC/POS thermal printer.
class EscPosCharsetEncoding {
  /// Creates a charset configuration with [charsetName] and optional
  /// ESC/POS code table ID [escPosCharsetId].
  EscPosCharsetEncoding(String charsetName, [int? escPosCharsetId])
      : name = charsetName,
        charsetId = escPosCharsetId,
        _command = escPosCharsetId != null
            ? Uint8List.fromList(<int>[0x1B, 0x74, escPosCharsetId & 0xFF])
            : Uint8List(0);

  /// UTF-8 encoding without an `ESC t` single-byte code page switch.
  factory EscPosCharsetEncoding.utf8({int? escPosCharsetId}) =>
      EscPosCharsetEncoding('utf-8', escPosCharsetId);

  /// Windows-1252 (WPC1252, `ESC t 16`) — default Western Latin code page.
  static final EscPosCharsetEncoding windows1252 =
      EscPosCharsetEncoding('windows-1252', 16);

  /// PC437 (`ESC t 0`) — USA, Standard Europe.
  static final EscPosCharsetEncoding cp437 = EscPosCharsetEncoding('cp437', 0);

  /// PC850 (`ESC t 2`) — Multilingual Latin-1.
  static final EscPosCharsetEncoding cp850 = EscPosCharsetEncoding('cp850', 2);

  /// PC858 (`ESC t 19`) — Multilingual Latin-1 + Euro symbol.
  static final EscPosCharsetEncoding cp858 = EscPosCharsetEncoding('cp858', 19);

  /// ISO-8859-1 / Latin-1 (`ESC t 16`).
  static final EscPosCharsetEncoding iso88591 =
      EscPosCharsetEncoding('iso-8859-1', 16);

  /// Canonical charset name (e.g. `'windows-1252'`, `'cp437'`, `'utf-8'`).
  final String name;

  /// ESC/POS `ESC t` table identifier, or `null` when omitted.
  final int? charsetId;

  final Uint8List _command;

  /// Raw `ESC t n` command bytes (empty if [charsetId] is `null`).
  Uint8List get command => _command;

  /// Legacy alias for [command].
  @Deprecated('Use command instead.')
  List<int> get getCommand => _command;

  /// Legacy alias for [name].
  @Deprecated('Use name instead.')
  String get getName => name;

  /// Encodes [text] into bytes matching [name].
  ///
  /// When [allowFallback] is `true` (default), characters outside the target
  /// single-byte code page are replaced with `'?'` (`0x3F`) instead of
  /// aborting the print job. Set [allowFallback] to `false` to throw an
  /// [EscPosEncodingException] on unencodable characters.
  Uint8List encode(String text, {bool allowFallback = true}) {
    if (text.isEmpty) return Uint8List(0);

    final String normalized = name.trim().toLowerCase();
    if (normalized == 'utf-8' || normalized == 'utf8') {
      return utf8.encode(text);
    }

    final Encoding? resolved = Charset.getByName(normalized);
    if (resolved is CodePage) {
      try {
        return resolved.encode(
          text,
          invalidCharacter: allowFallback ? 0x3F : null,
        );
      } on FormatException catch (error) {
        throw EscPosEncodingException(
          'Character cannot be encoded in $name: ${error.message}',
          cause: error,
        );
      }
    }

    if (resolved != null) {
      try {
        final List<int> encoded = resolved.encode(text);
        return encoded is Uint8List ? encoded : Uint8List.fromList(encoded);
      } on Object catch (error) {
        if (!allowFallback) {
          throw EscPosEncodingException(
            'Failed to encode text with $name: $error',
            cause: error,
          );
        }
        return _encodeSingleByteFallback(text);
      }
    }

    if (!allowFallback) {
      throw EscPosEncodingException('Unsupported charset encoding: $name');
    }
    return windows1252.encode(text, allowFallback: true);
  }

  /// Returns the number of printer character cells occupied by [text] under
  /// this encoding.
  int byteLength(String text) => encode(text, allowFallback: true).length;

  static Uint8List _encodeSingleByteFallback(String text) {
    final List<int> bytes = <int>[];
    for (final int rune in text.runes) {
      bytes.add(rune <= 0xFF ? rune : 0x3F);
    }
    return Uint8List.fromList(bytes);
  }
}
