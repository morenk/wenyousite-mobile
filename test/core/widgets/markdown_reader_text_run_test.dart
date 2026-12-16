import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown_body.dart';

void main() {
  testWidgets('长中文正文按连续文本读取，兼容语法不再逐字试探每个位置', (tester) async {
    final paragraph = '当我读到这段很长的文字时，前一楼的图片已经加载。' * 60;
    final data = '**上文**$paragraph~~下文~~';
    final rules = await _rules(tester, data);
    final visits = _Visits();
    final nodes = _parse(data, [visits, ...rules]);
    expect(nodes.map((node) => node.textContent).join(), '上文$paragraph下文');
    expect((nodes.first as md.Element).tag, 'strong');
    expect((nodes.last as md.Element).tag, 'del');
    expect(visits.count, lessThan(25));
  });

  testWidgets('连续汉字旁的嵌套格式、代码、图片、链接、提及和换行保持原来的边界', (tester) async {
    final rules = await _rules(tester, '**一段中文**');
    final nested = _parse('***A段，中文！***', rules);
    expect(nested.single.textContent, 'A段，中文！');
    final emphasis = nested.single as md.Element;
    expect(emphasis.tag, 'em');
    final strong = emphasis.children!.single as md.Element;
    expect(strong.tag, 'strong');
    expect(strong.children!.single, isA<md.Text>());

    final result = _parse(
      '前面“文字”。 [站点](https://example.com)中文！![插图](https://example.com/p.png)\n'
      '中文`代码中文`甲 @全体玩家 末尾',
      rules,
    );
    final elements = result.whereType<md.Element>();
    expect(elements.where((e) => e.tag == 'a').single.textContent, '站点');
    expect(
      elements.where((e) => e.tag == 'img').single.attributes['alt'],
      '插图',
    );
    expect(elements.where((e) => e.tag == 'code').single.textContent, '代码中文');
    expect(elements.where((e) => e.textContent == '@全体玩家'), hasLength(1));
    expect(result.map((n) => n.textContent).join(), contains('中文！'));
    expect(result.map((n) => n.textContent).join(), contains('\n中文'));
  });
}

Future<List<md.InlineSyntax>> _rules(WidgetTester tester, String source) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(child: WenyouMarkdown(data: source)),
      ),
    ),
  );
  final body = tester.widget<WenyouMarkdownBody>(
    find.byType(WenyouMarkdownBody),
  );
  return body.inlineSyntaxes!.toList();
}

List<md.Node> _parse(String data, List<md.InlineSyntax> rules) => md.Document(
  inlineSyntaxes: rules,
  extensionSet: md.ExtensionSet.gitHubFlavored,
  encodeHtml: false,
).parseInline(data);

class _Visits extends md.InlineSyntax {
  _Visits() : super(r'(?!)');
  int count = 0;

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    count++;
    return false;
  }

  @override
  bool onMatch(md.InlineParser parser, Match match) => false;
}
