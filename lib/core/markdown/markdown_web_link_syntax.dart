import 'package:markdown/markdown.dart' as md;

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
