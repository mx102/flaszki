import 'package:flutter/gestures.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

/// Renders the GitHub-flavored Markdown subset our docs use (headings,
/// paragraphs, lists, tables, bold/italic, inline code, links). Absolute
/// http(s) links open via [openUrl]; relative ones are styled, not tappable.
class MarkdownView extends StatelessWidget {
  const MarkdownView(this.source, {super.key, this.openUrl});

  final String source;
  final Future<bool> Function(Uri url)? openUrl;

  @override
  Widget build(BuildContext context) {
    final nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    ).parse(source);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final n in nodes) ..._block(context, n)],
    );
  }

  Iterable<Widget> _block(BuildContext context, md.Node node) sync* {
    final t = Theme.of(context).textTheme;
    if (node is! md.Element) {
      final text = node.textContent.trim();
      if (text.isNotEmpty) yield _para(Text(text, style: t.bodyMedium));
      return;
    }
    switch (node.tag) {
      case 'h1':
        yield _gap(Text.rich(_inline(context, node, t.headlineSmall)), 8);
      case 'h2':
        yield _gap(Text.rich(_inline(context, node, t.titleLarge)), 6, top: 12);
      case 'h3' || 'h4' || 'h5' || 'h6':
        yield _gap(Text.rich(_inline(context, node, t.titleMedium)), 4, top: 8);
      case 'p':
        yield _para(Text.rich(_inline(context, node, t.bodyMedium)));
      case 'ul' || 'ol':
        var i = 0;
        for (final li in node.children ?? const <md.Node>[]) {
          i++;
          yield Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 20,
                  child: Text(
                    node.tag == 'ul' ? '•' : '$i.',
                    style: t.bodyMedium,
                  ),
                ),
                Expanded(child: Text.rich(_inline(context, li, t.bodyMedium))),
              ],
            ),
          );
        }
        yield const SizedBox(height: 8);
      case 'table':
        yield _para(_table(context, node));
      case 'hr':
        yield const Divider();
      default:
        yield _para(Text.rich(_inline(context, node, t.bodyMedium)));
    }
  }

  Widget _table(BuildContext context, md.Element table) {
    final t = Theme.of(context).textTheme;
    final rows = <TableRow>[];
    for (final section in table.children!.whereType<md.Element>()) {
      for (final tr in section.children!.whereType<md.Element>()) {
        rows.add(
          TableRow(
            children: [
              for (final cell in tr.children!.whereType<md.Element>())
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text.rich(
                    _inline(
                      context,
                      cell,
                      cell.tag == 'th'
                          ? t.labelLarge?.copyWith(fontWeight: FontWeight.bold)
                          : t.bodySmall,
                    ),
                  ),
                ),
            ],
          ),
        );
      }
    }
    return Table(
      border: TableBorder.all(color: Theme.of(context).dividerColor),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: rows,
    );
  }

  /// Inline content of [node] as one span tree.
  InlineSpan _inline(BuildContext context, md.Node node, TextStyle? style) {
    if (node is md.Text) return TextSpan(text: node.text, style: style);
    if (node is! md.Element) return TextSpan(text: node.textContent);
    final kids = node.children ?? const <md.Node>[];
    TextStyle? s = style;
    GestureRecognizer? onTap;
    switch (node.tag) {
      case 'strong':
        s =
            style?.copyWith(fontWeight: FontWeight.bold) ??
            const TextStyle(fontWeight: FontWeight.bold);
      case 'em':
        s = (style ?? const TextStyle()).copyWith(fontStyle: FontStyle.italic);
      case 'code':
        s = (style ?? const TextStyle()).copyWith(
          fontFamily: 'monospace',
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest
              .withValues(alpha: 0.5),
        );
      case 'a':
        final href = Uri.tryParse(node.attributes['href'] ?? '');
        s = (style ?? const TextStyle()).copyWith(
          color: Theme.of(context).colorScheme.primary,
        );
        final open = openUrl;
        if (open != null && href != null && href.hasScheme) {
          s = s.copyWith(decoration: TextDecoration.underline);
          onTap = TapGestureRecognizer()..onTap = () => open(href);
        }
      case 'br':
        return const TextSpan(text: '\n');
    }
    if (onTap != null) {
      // Recognizer must sit on a leaf span holding the text.
      return TextSpan(text: node.textContent, style: s, recognizer: onTap);
    }
    return TextSpan(
      style: s,
      children: [for (final k in kids) _inline(context, k, s)],
    );
  }

  Widget _para(Widget w) => _gap(w, 8);

  Widget _gap(Widget w, double bottom, {double top = 0}) => Padding(
    padding: EdgeInsets.only(top: top, bottom: bottom),
    child: w,
  );
}
