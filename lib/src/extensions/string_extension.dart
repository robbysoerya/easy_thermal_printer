import 'dart:math' as math;

extension StringExtension on String {
  /// Word-wraps this string into lines of at most `length - numSpace`
  /// characters, hard-splitting individual words that exceed the width.
  List<String> splitByLength(int length, {int numSpace = 0}) {
    final int maxLen = math.max(1, length - numSpace);
    if (isEmpty) return <String>[''];

    final List<String> pieces = <String>[];
    final List<String> words = split(' ');
    String currentLine = '';

    void pushHardWrapped(String token) {
      for (int i = 0; i < token.length; i += maxLen) {
        final int end = math.min(i + maxLen, token.length);
        final String chunk = token.substring(i, end);
        if (end < token.length) {
          pieces.add(chunk);
        } else {
          currentLine = chunk;
        }
      }
    }

    for (final String word in words) {
      if (currentLine.isEmpty) {
        if (word.length <= maxLen) {
          currentLine = word;
        } else {
          pushHardWrapped(word);
        }
      } else {
        final String candidate = '$currentLine $word';
        if (candidate.length <= maxLen) {
          currentLine = candidate;
        } else {
          pieces.add(currentLine);
          currentLine = '';
          if (word.length <= maxLen) {
            currentLine = word;
          } else {
            pushHardWrapped(word);
          }
        }
      }
    }

    if (currentLine.isNotEmpty) {
      pieces.add(currentLine);
    }

    return pieces;
  }
}
