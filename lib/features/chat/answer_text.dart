import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Renders the small Markdown subset the AI Astrologer uses: paragraphs,
/// `#` headings, `-`/`*` bullets, `1.` numbered items, `**bold**`, `*italic*`.
class AnswerText extends StatelessWidget {
  const AnswerText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final base = TextStyle(color: c.text, fontSize: 14.5, height: 1.5);
    final blocks = <Widget>[];

    for (final raw in text.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        if (blocks.isNotEmpty && blocks.last is! SizedBox) {
          blocks.add(const SizedBox(height: 8));
        }
        continue;
      }
      final t = line.trimLeft();
      final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(t);
      final bullet = RegExp(r'^[-*•]\s+(.*)$').firstMatch(t);
      final number = RegExp(r'^(\d+)[.)]\s+(.*)$').firstMatch(t);
      final indent = line.length - t.length >= 2 ? 16.0 : 0.0;

      if (heading != null) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Text.rich(
              _inline(
                heading.group(1)!,
                base.copyWith(
                  color: c.gold,
                  fontFamily: AppTheme.serif,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        );
      } else if (bullet != null || number != null) {
        final marker = bullet != null ? '✦' : '${number!.group(1)}.';
        final body = bullet != null ? bullet.group(1)! : number!.group(2)!;
        blocks.add(
          Padding(
            padding: EdgeInsets.only(left: indent, top: 2, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 20,
                  child: Text(
                    marker,
                    style: base.copyWith(
                      color: c.gold,
                      fontSize: bullet != null ? 10 : 14.5,
                      height: bullet != null ? 2.3 : 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(child: Text.rich(_inline(body, base))),
              ],
            ),
          ),
        );
      } else {
        blocks.add(Text.rich(_inline(t, base)));
      }
    }
    while (blocks.isNotEmpty && blocks.last is SizedBox) {
      blocks.removeLast();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }

  /// **bold** and *italic* runs.
  static TextSpan _inline(String s, TextStyle base) {
    final spans = <TextSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|\*(?!\s)(.+?)\*|__(.+?)__');
    var i = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > i) spans.add(TextSpan(text: s.substring(i, m.start)));
      if (m.group(1) != null || m.group(3) != null) {
        spans.add(
          TextSpan(
            text: m.group(1) ?? m.group(3),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: m.group(2),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      i = m.end;
    }
    if (i < s.length) spans.add(TextSpan(text: s.substring(i)));
    return TextSpan(style: base, children: spans);
  }
}
