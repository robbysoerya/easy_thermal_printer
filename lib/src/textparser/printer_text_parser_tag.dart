import 'dart:collection';

/// Parses a single XML-like tag (`<font size='big'>`, `<b size="tall">`, `</b>`)
/// supporting both single-quoted and double-quoted attributes safely.
class PrinterTextParserTag {
  PrinterTextParserTag(String rawTag) {
    final String tag = rawTag.trim();
    if (!tag.startsWith('<') || !tag.endsWith('>')) {
      return;
    }

    _length = tag.length;
    final String inner = tag.substring(1, tag.length - 1).trim();
    if (inner.isEmpty) {
      return;
    }

    if (inner.startsWith('/')) {
      _isCloseTag = true;
      final String closeName = inner.substring(1).trim().toLowerCase();
      final int spaceIdx = closeName.indexOf(RegExp(r'\s'));
      _tagName = spaceIdx == -1 ? closeName : closeName.substring(0, spaceIdx);
      return;
    }

    final int spaceIdx = inner.indexOf(RegExp(r'\s'));
    if (spaceIdx == -1) {
      _tagName = inner.toLowerCase();
      return;
    }

    _tagName = inner.substring(0, spaceIdx).toLowerCase();
    final String attrSection = inner.substring(spaceIdx + 1);
    for (final RegExpMatch match in _attrRegex.allMatches(attrSection)) {
      final String? name = match.group(1)?.toLowerCase();
      final String? value = match.group(3);
      if (name != null && name.isNotEmpty && value != null) {
        attributes[name] = value;
      }
    }
  }

  static final RegExp _attrRegex =
      RegExp(r"([a-zA-Z0-9_-]+)\s*=\s*(['\x22])(.*?)\2");

  String _tagName = '';
  final HashMap<String, String> attributes = HashMap<String, String>();
  int _length = 0;
  bool _isCloseTag = false;

  String get getTagName => _tagName;

  HashMap<String, String> get getAttributes => attributes;

  String? getAttribute(String key) => attributes[key.toLowerCase()];

  bool hasAttribute(String key) => attributes.containsKey(key.toLowerCase());

  int get getLength => _length;

  bool get isCloseTag => _isCloseTag;
}
