import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:wenyousite_mobile/core/markdown/markdown_inline_compatibility_syntax.dart';

/// 模拟校验链接来源的后续解析器，避免网页兼容逻辑抢占普通用户链接。
class _SourceLinks extends md.LinkSyntax {
  final destinations = <String>[];

  @override
  md.Node createNode(
    String destination,
    String? title, {
    required List<md.Node> Function() getChildren,
  }) {
    destinations.add(destination);
    return super.createNode(destination, title, getChildren: getChildren);
  }
}

void main() {
  for (final href in [
    '/users/user-peer',
    '/users/user-peer?identityMode=ACCOUNT',
    '/users/user-peer?rpIdentityId=c00000000000000000000000b',
  ]) {
    for (final label in [r'\@同名', '**@同名**', '~~@同名~~', '普通昵称']) {
      test('同段外链不拦截其他解析器的 $label $href', () {
        final other = _SourceLinks();
        final document = md.Document(
          encodeHtml: false,
          extensionSet: md.ExtensionSet.gitHubFlavored,
          inlineSyntaxes: [
            ...MarkdownInlineCompatibilitySyntax.create(),
            other,
          ],
        );
        final nodes = document.parseInline(
          '[$label]($href)'
          r'[章节 \[二\]](https://example.com/?a=1\&copy;=b)'
          '[@同名]($href)[$label]($href)',
        );
        expect(other.destinations, [href, href, href]);
        expect(
          nodes.whereType<md.Element>().map((node) => node.attributes['href']),
          [href, 'https://example.com/?a=1&copy;=b', href, href],
        );
      });
    }
  }

  test('只有外链内的邮箱保持标签文字，独立邮箱与显式 mailto 仍有目标', () {
    final document = md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      inlineSyntaxes: MarkdownInlineCompatibilitySyntax.create(),
    );
    final nodes = document.parseInline(
      r'[邮件 \<name@example.org\>](https://example.com/?a=1\&x=2) '
      'name@example.org [回复](mailto:name@example.org)',
    );
    final links = nodes.whereType<md.Element>().where(
      (node) => node.tag == 'a',
    );
    expect(links.map((node) => node.attributes['href']), [
      'https://example.com/?a=1&x=2',
      'mailto:name@example.org',
      'mailto:name@example.org',
    ]);
    expect(links.first.textContent, '邮件 <name@example.org>');
    expect(links.first.children!.whereType<md.Element>(), isEmpty);
  });
}
