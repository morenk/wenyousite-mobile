import 'package:markdown/markdown.dart' as md;
import 'package:wenyousite_mobile/core/markdown/markdown_inline_source.dart';

/// 保留网页编辑器在链接地址里转义的字面符号。地址边界、协议、标题与
/// 标签仍由原解析器和上层的白名单处理，不扫描代码或普通正文。
class MarkdownWebLinkSyntax extends md.LinkSyntax {
  static final _entityStart = RegExp(
    r'&(?=(?:[a-zA-Z][a-zA-Z0-9]*|#[0-9]+|#[xX][a-fA-F0-9]+);)',
  );
  static final _external = RegExp(
    r'^(?:https?://|mailto:)',
    caseSensitive: false,
  );

  static String encodeDestination(String href) =>
      _external.hasMatch(href) ? href.replaceAll(_entityStart, r'\&') : href;

  // 先由原生解析器确定外链边界。全局接管 [ 会让后续的用户链接解析器
  // 丢失原始标签和来源身份，尤其是普通用户链接与真实提及混排时。
  final _openings = Expando<Set<int>>();

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final start = startMatchPos ?? parser.pos;
    if (!parser.source.startsWith('[', start)) return false;
    final openings = _openings[parser] ??= _webOpenings(parser.source);
    return openings.contains(start) && super.tryMatch(parser, startMatchPos);
  }

  static Set<int> _webOpenings(String source) {
    if (!source.contains('](')) return const {};
    final openings = <int>{};
    MarkdownInlineSource.analyze(
      source,
      onLink: (opening, target) {
        if (!source.startsWith('(', target.start)) return;
        final destination = source.substring(target.start + 1, target.end - 1);
        if (_external.hasMatch(destination) &&
            (destination.contains(r'\&') ||
                destination.contains('[') ||
                source.substring(opening, target.start).contains('@'))) {
          openings.add(opening);
        }
      },
    );
    return openings;
  }

  // GFM 会在外链标签内再次生成邮件锚点。这里只保留其文字，
  // 独立的自动邮箱及显式 mailto 链接继续由原解析器处理。
  static void _keepEmailText(List<md.Node> children) {
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      if (child is! md.Element) continue;
      if (child.tag == 'a' &&
          child.attributes['href'] == 'mailto:${child.textContent}') {
        children[i] = md.Text(child.textContent);
      } else if (child.children case final nested?) {
        _keepEmailText(nested);
      }
    }
  }

  @override
  md.Node createNode(
    String destination,
    String? title, {
    required List<md.Node> Function() getChildren,
  }) {
    final external = _external.hasMatch(destination);
    // markdown 7.3.1 先去掉反斜杠再解析实体。让已转义的 & 仅解码一次，
    // 未转义的 &amp; 等旧写法保持原有含义。
    final node = super.createNode(
      external ? destination.replaceAll(r'\&', '&amp;') : destination,
      title,
      getChildren: getChildren,
    );
    if (external && node is md.Element && node.children != null) {
      _keepEmailText(node.children!);
    }
    if (external && node is md.Element && destination.contains('[')) {
      // 仅当查询方括号是唯一规范化差异时才还原，不能全局解码原有 %5B。
      final query = destination.indexOf('?');
      if (query >= 0 && destination.indexOf('[') > query) {
        final raw = destination.replaceAllMapped(
          RegExp(r'\\([&\[\]])'),
          (match) => match[1]!,
        );
        if (raw.replaceAll('[', '%5B').replaceAll(']', '%5D') ==
            node.attributes['href']) {
          node.attributes['href'] = raw;
        }
      }
    }
    return node;
  }
}
