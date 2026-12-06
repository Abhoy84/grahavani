/// Turning a written (markdown) answer into sentences a voice can read.
abstract final class SpokenText {
  /// Plain text for a voice: markdown marks, bullets, headings, links and
  /// emojis removed, spaces tidied. A bullet or heading line becomes its own
  /// sentence.
  static String clean(String text) {
    var s = text;
    // [label](url) -> label
    s = s.replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!);
    final lines = <String>[];
    for (var line in s.split('\n')) {
      line = line.trim();
      if (line.isEmpty) continue;
      // Headings, quotes and bullets ("# ", "> ", "- ", "* ", "1. ", "1) ").
      line = line.replaceFirst(RegExp(r'^(#{1,6}\s+|>\s*|[-*+•]\s+|\d{1,2}[.)]\s+)'), '');
      line = line
          .replaceAll(RegExp(r'\*{1,3}|_{2,3}|`+|~~'), '')
          .replaceAll(RegExp(r'(?<=\s|^)_(?=\S)|(?<=\S)_(?=[\s.,!?;:)]|$)'), '')
          .replaceAll('°', ' degrees')
          .replaceAll(RegExp(r'\s*/\s*'), ' or ')
          .replaceAll(RegExp(r'[#|<>]'), ' ');
      line = _stripEmoji(line).replaceAll(RegExp(r'\s+'), ' ').trim();
      if (line.isEmpty) continue;
      if (!RegExp(r'[.!?।:;,]$').hasMatch(line)) line = '$line.';
      lines.add(line);
    }
    return lines.join(' ');
  }

  static String _stripEmoji(String s) => s.replaceAll(
    RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}]', unicode: true),
    '',
  );

  /// The voice language for [text] (BCP-47): Hindi for Devanagari, Bengali
  /// for Bengali script, otherwise Indian English.
  static String language(String text) {
    var deva = 0, beng = 0, latin = 0;
    for (final r in text.runes) {
      if (r >= 0x0900 && r <= 0x097F) {
        deva++;
      } else if (r >= 0x0980 && r <= 0x09FF) {
        beng++;
      } else if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A)) {
        latin++;
      }
    }
    if (deva > 0 && deva >= beng && deva * 2 >= latin) return 'hi-IN';
    if (beng > 0 && beng * 2 >= latin) return 'bn-IN';
    return 'en-IN';
  }
}

/// Cuts an answer that is still being written into whole sentences, so the
/// voice can start before the answer is finished.
///
/// Feed it the WHOLE answer so far each time ([feed]); it returns only the
/// sentences that are new and complete. [finish] returns what is left.
class SentenceFeeder {
  /// Sentences longer than this are cut at a comma or space, so the voice
  /// does not wait for a very long sentence to finish.
  static const maxLength = 220;

  String _seen = '';
  int _used = 0;

  /// True when the last [feed] found that the answer started over (another
  /// model took over): the earlier sentences no longer belong to it.
  bool restarted = false;

  List<String> feed(String whole) {
    restarted = false;
    if (!whole.startsWith(_seen.substring(0, _used))) {
      restarted = true;
      _used = 0;
    }
    _seen = whole;
    final out = <String>[];
    while (true) {
      final end = _nextEnd(whole, _used);
      if (end == null) break;
      _emit(whole.substring(_used, end), out);
      _used = end;
    }
    return out;
  }

  /// The rest of the answer after it is complete.
  List<String> finish(String whole) {
    final out = feed(whole);
    _emit(whole.substring(_used), out);
    _used = whole.length;
    _seen = whole;
    return out;
  }

  static void _emit(String raw, List<String> out) {
    final s = SpokenText.clean(raw);
    if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(s)) out.add(s);
  }

  /// End (exclusive) of the next complete sentence starting at [from], or
  /// null when the sentence is not finished yet.
  static int? _nextEnd(String s, int from) {
    final rest = s.substring(from);
    // Sentence end: . ! ? or the Hindi/Bengali danda, then optional closing
    // marks (**, quotes, brackets), then a space; or any line break.
    final m = RegExp(r'''[.!?।॥](?:[*_"'”’)\]]*)(?=\s)|\n''').firstMatch(rest);
    if (m != null) {
      final end = from + m.end;
      if (m.end <= maxLength) return end;
    }
    if (rest.length > maxLength) {
      // Too long without an end: cut at the last comma, else the last space.
      final window = rest.substring(0, maxLength);
      var cut = window.lastIndexOf(RegExp(r'[,;:]\s'));
      if (cut > 40) return from + cut + 1;
      cut = window.lastIndexOf(' ');
      if (cut > 40) return from + cut;
      return from + maxLength;
    }
    return null;
  }
}
