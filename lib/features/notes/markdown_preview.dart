import 'package:flutter/material.dart';

import '../../design/tokens.dart';

/// Lightweight Markdown renderer used by the editor preview.
///
/// Supports headings, paragraphs, bullet/numbered lists, task lists,
/// blockquotes, fenced code blocks, horizontal rules and the common inline
/// styles (bold, italic, strikethrough, inline code, links). It is intentionally
/// small and dependency free; it renders content and never mutates it.
class MarkdownPreview extends StatelessWidget {
  const MarkdownPreview({super.key, required this.markdown, this.padding = EdgeInsets.zero});

  final String markdown;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (markdown.trim().isEmpty) {
      return Padding(
        padding: padding.add(const EdgeInsets.all(AppSpacing.lg)),
        child: Text('Nothing to preview yet.', style: theme.textTheme.bodySmall),
      );
    }
    return SingleChildScrollView(
      padding: padding.add(const EdgeInsets.symmetric(vertical: AppSpacing.xs)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _buildBlocks(context, markdown.split('\n')),
      ),
    );
  }

  List<Widget> _buildBlocks(BuildContext context, List<String> lines) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<Widget> blocks = <Widget>[];
    int index = 0;

    while (index < lines.length) {
      final String trimmed = lines[index].trim();

      if (trimmed.isEmpty) {
        index++;
        continue;
      }

      // Fenced code block.
      if (trimmed.startsWith('```')) {
        final String language = trimmed.substring(3).trim();
        final List<String> code = <String>[];
        index++;
        while (index < lines.length && !lines[index].trim().startsWith('```')) {
          code.add(lines[index]);
          index++;
        }
        index++;
        blocks.add(_CodeBlock(code: code.join('\n'), language: language));
        continue;
      }

      // Heading.
      final RegExpMatch? heading = RegExp(r'^(#{1,4})\s+(.*)$').firstMatch(trimmed);
      if (heading != null) {
        final int level = heading.group(1)!.length;
        final TextStyle style = _headingStyle(theme, level);
        blocks.add(Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 4.0),
          child: Text.rich(
            TextSpan(children: parseInlineSpans(heading.group(2)!, style, scheme)),
            style: style,
          ),
        ));
        index++;
        continue;
      }

      // Horizontal rule.
      if (RegExp(r'^([-*_])\s*\1\s*\1+$').hasMatch(trimmed)) {
        blocks.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Divider(),
        ));
        index++;
        continue;
      }

      // Blockquote.
      if (trimmed.startsWith('>')) {
        final List<String> quote = <String>[];
        while (index < lines.length && lines[index].trim().startsWith('>')) {
          quote.add(lines[index].trim().replaceFirst(RegExp(r'^>\s?'), ''));
          index++;
        }
        final TextStyle textStyle = theme.textTheme.bodyMedium ?? const TextStyle();
        blocks.add(Container(
          margin: const EdgeInsets.symmetric(vertical: 4.0),
          padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 6.0, 0.0, 6.0),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: scheme.primary.withValues(alpha: 0.6), width: 3.0)),
          ),
          child: Text.rich(
            TextSpan(children: parseInlineSpans(quote.join('\n'), textStyle, scheme)),
            style: textStyle,
          ),
        ));
        continue;
      }

      // Task list.
      if (RegExp(r'^[-*]\s+\[[ xX]\]').hasMatch(trimmed)) {
        final List<Widget> items = <Widget>[];
        while (index < lines.length && RegExp(r'^[-*]\s+\[[ xX]\]').hasMatch(lines[index].trim())) {
          final String item = lines[index].trim();
          final bool checked = item.contains('[x]') || item.contains('[X]');
          final String text = item.replaceFirst(RegExp(r'^[-*]\s+\[[ xX]\]\s*'), '');
          items.add(_TaskRow(checked: checked, text: text));
          index++;
        }
        blocks.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: items),
        ));
        continue;
      }

      // Bullet list.
      if (RegExp(r'^[-*+]\s+').hasMatch(trimmed)) {
        final List<Widget> items = <Widget>[];
        while (index < lines.length && RegExp(r'^[-*+]\s+').hasMatch(lines[index].trim())) {
          final String text = lines[index].trim().replaceFirst(RegExp(r'^[-*+]\s+'), '');
          items.add(_BulletRow(marker: '•', text: text));
          index++;
        }
        blocks.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: items),
        ));
        continue;
      }

      // Numbered list.
      if (RegExp(r'^\d+[.)]\s+').hasMatch(trimmed)) {
        final List<Widget> items = <Widget>[];
        while (index < lines.length && RegExp(r'^\d+[.)]\s+').hasMatch(lines[index].trim())) {
          final String item = lines[index].trim();
          final String marker = RegExp(r'^\d+[.)]').stringMatch(item) ?? '1.';
          final String text = item.replaceFirst(RegExp(r'^\d+[.)]\s+'), '');
          items.add(_BulletRow(marker: marker, text: text));
          index++;
        }
        blocks.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: items),
        ));
        continue;
      }

      // Paragraph: consume consecutive plain lines.
      final List<String> paragraph = <String>[];
      while (index < lines.length) {
        final String current = lines[index].trim();
        if (current.isEmpty ||
            current.startsWith('```') ||
            current.startsWith('#') ||
            current.startsWith('>') ||
            RegExp(r'^[-*+]\s+').hasMatch(current) ||
            RegExp(r'^\d+[.)]\s+').hasMatch(current)) {
          break;
        }
        paragraph.add(current);
        index++;
      }
      final TextStyle bodyStyle = theme.textTheme.bodyLarge ?? const TextStyle();
      blocks.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 3.0),
        child: Text.rich(
          TextSpan(children: parseInlineSpans(paragraph.join(' '), bodyStyle, scheme)),
          style: bodyStyle,
        ),
      ));
    }

    if (blocks.isEmpty) {
      blocks.add(Text('Nothing to preview yet.', style: theme.textTheme.bodySmall));
    }
    return blocks;
  }

  static TextStyle _headingStyle(ThemeData theme, int level) {
    switch (level) {
      case 1:
        return (theme.textTheme.headlineSmall ?? const TextStyle()).copyWith(fontWeight: FontWeight.w700);
      case 2:
        return (theme.textTheme.titleLarge ?? const TextStyle()).copyWith(fontWeight: FontWeight.w700);
      case 3:
        return (theme.textTheme.titleMedium ?? const TextStyle()).copyWith(fontWeight: FontWeight.w600);
      default:
        return (theme.textTheme.titleSmall ?? const TextStyle()).copyWith(fontWeight: FontWeight.w600);
    }
  }
}

/// Parses inline markdown into text spans (bold, italic, strike, code, links).
List<InlineSpan> parseInlineSpans(String text, TextStyle base, ColorScheme scheme) {
  final List<InlineSpan> spans = <InlineSpan>[];
  final RegExp pattern = RegExp(
    r'(\*\*[^*]+\*\*|__[^_]+__|\*[^*\n]+\*|_[^_\n]+_|~~[^~]+~~|`[^`]+`|\[[^\]]+\]\([^)]+\))',
  );
  int cursor = 0;
  for (final RegExpMatch match in pattern.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start)));
    }
    final String token = match.group(0)!;
    if (token.startsWith('**') || token.startsWith('__')) {
      spans.add(TextSpan(
        text: token.substring(2, token.length - 2),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ));
    } else if (token.startsWith('~~')) {
      spans.add(TextSpan(
        text: token.substring(2, token.length - 2),
        style: const TextStyle(decoration: TextDecoration.lineThrough),
      ));
    } else if (token.startsWith('`')) {
      spans.add(TextSpan(
        text: token.substring(1, token.length - 1),
        style: TextStyle(
          fontFamily: 'Consolas',
          backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        ),
      ));
    } else if (token.startsWith('[')) {
      final int split = token.indexOf('](');
      final String label = token.substring(1, split);
      spans.add(TextSpan(
        text: label,
        style: TextStyle(color: scheme.primary, decoration: TextDecoration.underline),
      ));
    } else {
      spans.add(TextSpan(
        text: token.substring(1, token.length - 1),
        style: const TextStyle(fontStyle: FontStyle.italic),
      ));
    }
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor)));
  }
  return spans;
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.code, required this.language});

  final String code;
  final String language;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (language.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
              child: Text(language, style: theme.textTheme.labelSmall),
            ),
          Text(
            code,
            style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'Consolas', height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _BulletRow extends StatelessWidget {
  const _BulletRow({required this.marker, required this.text});

  final String marker;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle style = theme.textTheme.bodyLarge ?? const TextStyle();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 22.0, child: Text(marker, style: theme.textTheme.bodyMedium)),
          Expanded(
            child: Text.rich(
              TextSpan(children: parseInlineSpans(text, style, theme.colorScheme)),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.checked, required this.text});

  final bool checked;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            checked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
            size: 17.0,
            color: checked ? theme.colorScheme.primary : theme.iconTheme.color,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyLarge?.copyWith(
                decoration: checked ? TextDecoration.lineThrough : null,
                color: checked ? theme.textTheme.bodySmall?.color : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
