import 'package:eme_app_sdk/eme_app_sdk.dart' show ChatMessage, FormFieldType;
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/open_link.dart';

/// Opens web and mail addresses only: a message can hold any.
void _open(String url) {
  final scheme = Uri.tryParse(url)?.scheme;
  if (scheme == 'http' || scheme == 'https' || scheme == 'mailto') {
    openInNewTab(url);
  }
}

/// What a message says: plain text from people, and formatted text (Quill ops
/// or HTML) from the assistant.
class ChatMessageBody extends StatelessWidget {
  const ChatMessageBody({
    super.key,
    required this.message,
    required this.onChoice,
  });

  final ChatMessage message;

  /// A choice the assistant offers was tapped.
  final ValueChanged<Map<String, String>> onChoice;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    if (message.deltaOps.isNotEmpty) {
      final fields = message.formFields.where(
        (f) => f.type != FormFieldType.hidden,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final line in _lines(message.deltaOps)) _line(context, line),
          if (fields.isNotEmpty && !message.formSubmitted) ...[
            for (final field in fields)
              Text('${field.label}: ${field.value ?? ''}', style: style),
            const SizedBox(height: 4),
            Text(
              'Answer with a message.',
              style: style?.copyWith(fontStyle: FontStyle.italic),
            ),
          ],
        ],
      );
    }
    final text = message.text;
    if (message.userId == 'agent' && text.contains('<')) {
      return HtmlWidget(
        text,
        textStyle: style,
        onTapUrl: (url) {
          _open(url);
          return true;
        },
      );
    }
    return Text.rich(_linked(context, text), style: style);
  }

  /// The ops by line. In Quill the format of a line is on its line break.
  static List<({List<(String, Map)> parts, Map format})> _lines(List ops) {
    final lines = <({List<(String, Map)> parts, Map format})>[];
    var parts = <(String, Map)>[];
    for (final op in ops) {
      if (op is! Map || op['insert'] is! String) continue;
      final format = op['attributes'] is Map ? op['attributes'] as Map : {};
      final texts = (op['insert'] as String).split('\n');
      for (var i = 0; i < texts.length; i++) {
        if (i > 0) {
          lines.add((parts: parts, format: format));
          parts = [];
        }
        if (texts[i].isNotEmpty) parts.add((texts[i], format));
      }
    }
    if (parts.isNotEmpty) lines.add((parts: parts, format: const {}));
    while (lines.isNotEmpty && lines.last.parts.isEmpty) {
      lines.removeLast();
    }
    return lines;
  }

  Widget _line(
    BuildContext context,
    ({List<(String, Map)> parts, Map format}) line,
  ) {
    final theme = Theme.of(context).textTheme;
    final text = Text.rich(
      TextSpan(
        children: [
          for (final (text, format) in line.parts) _part(context, text, format),
        ],
      ),
      style: line.format['header'] == null
          ? theme.bodyMedium
          : theme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    );
    if (line.format['list'] == null) return text;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('  •  ', style: theme.bodyMedium),
        Flexible(child: text),
      ],
    );
  }

  InlineSpan _part(BuildContext context, String text, Map format) {
    final link = format['link'];
    if (link is! String) {
      return TextSpan(
        text: text,
        style: TextStyle(
          fontWeight: format['bold'] == true ? FontWeight.w600 : null,
          fontStyle: format['italic'] == true ? FontStyle.italic : null,
        ),
      );
    }
    // On the website these load a page into the chat; the rest are addresses.
    if (format['data-currentscenario'] == null) {
      return _link(context, text, () => _open(link));
    }
    return _link(
      context,
      text,
      () => onChoice({
        for (final MapEntry(:key, :value) in format.entries)
          if ('$key'.startsWith('data-') &&
              key != 'data-targetdiv' &&
              key != 'data-channel')
            '$key'.substring('data-'.length): '$value',
      }),
    );
  }

  static final _url = RegExp(r'https?://[^\s<>"]*[^\s<>".,;:!?)\]]');

  InlineSpan _linked(BuildContext context, String text) {
    final spans = <InlineSpan>[];
    var end = 0;
    for (final match in _url.allMatches(text)) {
      final url = match[0]!;
      spans
        ..add(TextSpan(text: text.substring(end, match.start)))
        ..add(_link(context, url, () => _open(url)));
      end = match.end;
    }
    spans.add(TextSpan(text: text.substring(end)));
    return TextSpan(children: spans);
  }

  InlineSpan _link(BuildContext context, String text, VoidCallback onTap) {
    final color = Theme.of(context).colorScheme.primary;
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: Semantics(
        link: true,
        child: InkWell(
          onTap: onTap,
          child: Text(
            text,
            style: TextStyle(
              color: color,
              decoration: TextDecoration.underline,
              decorationColor: color,
            ),
          ),
        ),
      ),
    );
  }
}
