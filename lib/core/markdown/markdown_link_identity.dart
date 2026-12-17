import 'package:markdown/markdown.dart' as md;
import 'package:wenyousite_mobile/core/markdown/markdown_mention_target.dart';

/// 仅保存在当前 Delta 的链接来源边界，不写入 Markdown 或 title。
const markdownLinkIdentityKey = 'wenyou_link_identity';
int _nextIdentity = 0;
String newMarkdownLinkIdentity() => '${++_nextIdentity}';

/// 只认可原文中的普通用户链接。外部地址输入、HTML 粘贴和新建链接
/// 没有此来源，不能借用站内路径或把一个已有来源移给另一个地址。
bool isSourceUserLink(Object? href, Object? identity) =>
    identity is _UserLinkIdentity && identity.href == href;

/// 来源只在本次编辑和应用内复制时有效。序列化供选区签名比较时
/// 仅导出边界编号，从外部 JSON 还原的属性不具备来源身份。
final class _UserLinkIdentity {
  _UserLinkIdentity(this.href);
  final String href;
  final String _id = newMarkdownLinkIdentity();

  String toJson() => _id;

  @override
  String toString() => _id;
}

Object copyMarkdownLinkIdentity(Object identity) =>
    identity is _UserLinkIdentity
    ? _UserLinkIdentity(identity.href)
    : newMarkdownLinkIdentity();

/// 以原始标签而非去除格式、反转义后的可见文字区分普通链接和提及。
/// 原始标签以 @ 开头的节点仍交给提及解析器，非法节点沿用源码保护。
final class MarkdownSourceUserLinkSyntax extends md.LinkSyntax {
  static Object? identityFor(md.Element node) {
    final href = node.attributes['href'];
    return href != null &&
            node.attributes[markdownLinkIdentityKey] == href &&
            MarkdownMentionTarget.parse(href) != null
        ? _UserLinkIdentity(href)
        : null;
  }

  @override
  Iterable<md.Node>? close(
    md.InlineParser parser,
    covariant md.SimpleDelimiter opener,
    md.Delimiter? closer, {
    String? tag,
    required List<md.Node> Function() getChildren,
  }) {
    final end = parser.pos;
    final nodes = super.close(
      parser,
      opener,
      closer,
      tag: tag,
      getChildren: getChildren,
    );
    if (nodes == null ||
        end <= opener.endPos ||
        parser.source[opener.endPos] == '@' ||
        !parser.source.startsWith('](/users/', end)) {
      return nodes;
    }
    for (final node in nodes.whereType<md.Element>()) {
      final href = node.attributes['href'];
      if (href != null &&
          parser.source.substring(end + 1, parser.pos + 1) == '($href)') {
        node.attributes[markdownLinkIdentityKey] = href;
      }
    }
    return nodes;
  }
}
