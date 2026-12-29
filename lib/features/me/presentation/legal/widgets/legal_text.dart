/// A block of a legal page as the app shows it.
sealed class LegalBlock {
  const LegalBlock(this.text);

  /// Its words; `**…**` marks what is bold.
  final String text;
}

/// The page's title (`# `).
final class LegalTitle extends LegalBlock {
  const LegalTitle(super.text);
}

/// A section's heading (`## `) or a part of one (`### `).
final class LegalHeading extends LegalBlock {
  const LegalHeading(super.text, {required this.minor});

  final bool minor;
}

/// A line of a list: [mark] is `•` or its number with a dot.
final class LegalItem extends LegalBlock {
  const LegalItem(super.text, {required this.mark});

  final String mark;
}

/// A paragraph.
final class LegalParagraph extends LegalBlock {
  const LegalParagraph(super.text);
}

/// A run of text, bold or not.
typedef LegalRun = ({String text, bool bold});

/// The blocks of a page written as `docs/legal/publish/` writes them: titles,
/// headings, lists and paragraphs. A paragraph's lines join into one.
List<LegalBlock> parseLegalText(String source) {
  final blocks = <LegalBlock>[];
  final paragraph = <String>[];
  void closeParagraph() {
    if (paragraph.isEmpty) return;
    blocks.add(LegalParagraph(paragraph.join(' ')));
    paragraph.clear();
  }

  final numbered = RegExp(r'^(\d+)\.\s+(.*)$');
  for (final raw in source.split('\n')) {
    final line = raw.trim();
    final number = numbered.firstMatch(line);
    if (line.isEmpty || line == '---') {
      closeParagraph();
    } else if (line.startsWith('### ')) {
      closeParagraph();
      blocks.add(LegalHeading(line.substring(4), minor: true));
    } else if (line.startsWith('## ')) {
      closeParagraph();
      blocks.add(LegalHeading(line.substring(3), minor: false));
    } else if (line.startsWith('# ')) {
      closeParagraph();
      blocks.add(LegalTitle(line.substring(2)));
    } else if (line.startsWith('- ') || line.startsWith('* ')) {
      closeParagraph();
      blocks.add(LegalItem(line.substring(2), mark: '•'));
    } else if (number != null) {
      closeParagraph();
      blocks.add(LegalItem(number.group(2)!, mark: '${number.group(1)}.'));
    } else {
      paragraph.add(line.startsWith('> ') ? line.substring(2) : line);
    }
  }
  closeParagraph();
  return blocks;
}

/// [text] cut at its `**` marks.
List<LegalRun> legalRuns(String text) {
  final parts = text.split('**');
  return [
    for (var i = 0; i < parts.length; i++)
      if (parts[i].isNotEmpty) (text: parts[i], bold: i.isOdd),
  ];
}
