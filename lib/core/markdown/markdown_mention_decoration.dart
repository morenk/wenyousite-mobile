import 'package:markdown/markdown.dart' as md;
import 'package:wenyousite_mobile/core/markdown/markdown_inline_compatibility_syntax.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_inline_runs.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_mention_target.dart';

typedef MarkdownWrappedMention = ({
  int end,
  Map<String, Object> payload,
  String before,
  String after,
});

/// 提及是单个可删除的原子，不能挂 Quill 格式。只记录阅读解析器确认
/// 包裹整个提及的定界符，保留原文，不把星号当作可见正文。
final class MarkdownMentionDecoration {
  const MarkdownMentionDecoration._(this.open, this.close);

  static const key = 'sourceDecoration';
  final String open;
  final String close;
  String toJson() => open;

  static final _candidate = RegExp(r'[*~_]\[@|~~');
  static final _markers = RegExp(r'^[*_~]{1,8}$');
  static Map<int, MarkdownWrappedMention> find(String source) {
    if (!source.contains('](/users/') ||
        !source.contains('[@') ||
        !_candidate.hasMatch(source)) {
      return const {};
    }
    final result = <int, MarkdownWrappedMention>{};
    final nodes = md.Document(
      inlineSyntaxes: [
        _MentionSyntax(),
        ...MarkdownInlineCompatibilitySyntax.create(),
      ],
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    ).parseInline(source);
    for (final node in nodes) {
      var inner = node;
      var before = '';
      var after = '';
      // 与普通文字合用删除线时，只接收一枚提及及左右纯文本。
      if (node is md.Element &&
          node.tag == 'del' &&
          (node.children?.length ?? 0) > 1) {
        final children = node.children!;
        final elements = children.whereType<md.Element>();
        if (elements.length != 1) continue;
        inner = elements.single;
        final index = children.indexOf(inner);
        before = children.take(index).map((e) => e.textContent).join();
        after = children.skip(index + 1).map((e) => e.textContent).join();
      }
      final grouped = before.isNotEmpty || after.isNotEmpty;
      var width = 0;
      while (inner is md.Element && inner.children?.length == 1) {
        final size = switch (inner.tag) {
          'em' => 1,
          'strong' || 'del' => 2,
          _ => 0,
        };
        if (size == 0) break;
        width += size;
        inner = inner.children!.single;
      }
      if (inner is! _Mention || width == 0 && !grouped) continue;
      var start = inner.start - width;
      var end = inner.end + width;
      if (start < 0 || end > source.length) continue;
      var open = source.substring(start, inner.start);
      var close = source.substring(inner.end, end);
      if (grouped) {
        final left = '~~${_text(before)}';
        final right = '${_text(after)}~~';
        start -= left.length;
        if (start < 0 ||
            !source.startsWith(left, start) ||
            !source.startsWith(right, end)) {
          continue;
        }
        end += right.length;
        open = '~~$open';
        close = '$close~~';
      }
      if (!_markers.hasMatch(open) || open.split('').reversed.join() != close) {
        continue;
      }
      result[start] = (
        end: end,
        before: before,
        after: after,
        payload: {
          ...inner.payload,
          key: MarkdownMentionDecoration._(open, close),
        },
      );
    }
    return result;
  }

  static String _text(String value) =>
      MarkdownInlineRuns.write([MarkdownInlineRun(value, const {})]);
}

final class _Mention extends md.Element {
  _Mention(this.start, this.end, this.payload) : super.empty('wenyou-mention');
  final int start;
  final int end;
  final Map<String, Object> payload;
}

final class _MentionSyntax extends md.InlineSyntax {
  _MentionSyntax()
    : super(MarkdownMentionTarget.nodePattern, startCharacter: 0x5b);
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final target = MarkdownMentionTarget.parse(match[2]!);
    final label = match[1]!;
    if (target == null || !target.acceptsLabel(label)) return false;
    parser.addNode(_Mention(match.start, match.end, target.toPayload(label)));
    return true;
  }
}
