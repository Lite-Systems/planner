import 'package:easy_localization/easy_localization.dart' as l10n show Bidi;
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';

final _heading = RegExp(r'^#{1,6}\s+(.*)$');
final _bullet = RegExp(r'^(\s*)(?:[-*•]|(\d+[.)]))\s+(.*)$');
// A link's text may hold brackets: "[[web] Fix the menu](https://…)".
final _inline = RegExp(
  r'\*\*(.+?)\*\*|\[((?:[^\[\]]|\[[^\[\]]*\])+)\]\(([^)\s]+)\)|`([^`]+)`',
);

/// The start of a summary as plain text, for a card.
String agentPlainText(String markdown) => markdown
    .split('\n')
    .where((line) => line.trim().isNotEmpty && !_heading.hasMatch(line))
    .map((line) => _bullet.firstMatch(line)?.group(3) ?? line.trim())
    .map(
      (line) => line.replaceAllMapped(
        _inline,
        (m) => m.group(1) ?? m.group(2) ?? m.group(4)!,
      ),
    )
    .join(' ');

/// Shows the little Markdown agents are asked for: headings, bullets, bold and
/// links. Images and HTML are not drawn, and only links to GitHub open,
/// because the text may repeat what strangers wrote.
class AgentMarkdown extends StatefulWidget {
  const AgentMarkdown(this.text, {super.key});

  final String text;

  @override
  State<AgentMarkdown> createState() => _AgentMarkdownState();
}

class _AgentMarkdownState extends State<AgentMarkdown> {
  final _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  static bool _opens(String url) => url.startsWith('https://github.com/');

  TextSpan _spans(String line, TextStyle style) {
    final children = <InlineSpan>[];
    var end = 0;
    for (final match in _inline.allMatches(line)) {
      children.add(TextSpan(text: line.substring(end, match.start)));
      end = match.end;
      final url = match.group(3);
      if (match.group(1) case final bold?) {
        // A link may stand inside bold text.
        children.add(_spans(bold, style.copyWith(fontWeight: FontWeight.w700)));
      } else if (url != null && _opens(url)) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => launchUrl(Uri.parse(url));
        _recognizers.add(recognizer);
        children.add(
          TextSpan(
            text: match.group(2),
            recognizer: recognizer,
            mouseCursor: SystemMouseCursors.click,
            style: TextStyle(
              color: AppColors.primaryText(context),
              decoration: TextDecoration.underline,
            ),
          ),
        );
      } else {
        children.add(TextSpan(text: match.group(2) ?? match.group(4)));
      }
    }
    children.add(TextSpan(text: line.substring(end)));
    return TextSpan(style: style, children: children);
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final body = AppText.note(context).copyWith(fontSize: 15);
    // The text keeps its own direction if the app changes language later.
    final rtl = l10n.Bidi.detectRtlDirectionality(widget.text);
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in widget.text.split('\n'))
            if (line.trim().isEmpty)
              const SizedBox(height: AppSpacing.sm)
            else if (_heading.firstMatch(line) case final heading?)
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.xs,
                ),
                child: Semantics(
                  header: true,
                  child: Text.rich(
                    _spans(heading.group(1)!, AppText.cardTitle(context)),
                  ),
                ),
              )
            else if (_bullet.firstMatch(line) case final bullet?)
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: bullet.group(1)!.length >= 2 ? AppSpacing.xl : 0,
                  bottom: AppSpacing.xs,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 18),
                      child: Text(bullet.group(2) ?? '•', style: body),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(child: Text.rich(_spans(bullet.group(3)!, body))),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text.rich(_spans(line.trim(), body)),
              ),
        ],
      ),
    );
  }
}
