import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/widgets/reading_markdown_cache.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown.dart';

void main() {
  test('正文复用限制条目、总量和超长单条，优先保留最近重新读过的条目', () {
    final cache = ReadingMarkdownCache();
    var calls = 0;
    String read(String text) => cache.putIfAbsent(text, () {
      calls++;
      return text;
    });
    for (var i = 0; i < 24; i++) {
      read('正文 $i');
    }
    read('正文 0');
    read('正文 24');
    read('正文 0');
    expect(calls, 25);
    read('正文 1');
    expect(calls, 26);
    final long = '正文' * 12000;
    read(long);
    read(long);
    expect(calls, 27);
    read('短句' * 1000);
    read(long);
    expect(calls, 29);
    read('字' * 30000);
    read('字' * 30000);
    expect(calls, 31);
    read(long);
    expect(calls, 31);
  });

  testWidgets('窗口复用不留旧手势，切换账号或替换窗口后清空', (tester) async {
    final scroll = ScrollController();
    final reading = ReadingQuickScrollController(
      scrollController: scroll,
      onUserNavigation: () {},
    );
    addTearDown(scroll.dispose);
    addTearDown(reading.dispose);
    const text = '**山林**里有一棵树';
    var tapped = -1;
    Future<void> mount(int index, String account, int revision) async {
      reading.synchronize(
        scope: ('thread', account),
        enabled: true,
        contentRevision: revision,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ReadingProgressViewport(
              controller: reading,
              child: SingleChildScrollView(
                controller: scroll,
                child: WenyouMarkdown(
                  key: ValueKey(index),
                  data: index < 2 ? text : '普通文字',
                  onTapText: () => tapped = index,
                ),
              ),
            ),
          ),
        ),
      );
    }

    await mount(0, 'a', 1);
    expect(reading.markdownCache.putIfAbsent(text, () => fail('应已预处理')), text);
    await mount(1, 'a', 1);
    await tester.tap(find.text('山林里有一棵树', findRichText: true).first);
    expect(tapped, 1);
    await mount(2, 'a', 2);
    expect(reading.markdownCache.putIfAbsent(text, () => '下一页'), '下一页');
    await mount(3, 'b', 2);
    expect(reading.markdownCache.putIfAbsent(text, () => '新会话'), '新会话');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('同一阅读行反复在普通文字、传送门、显式空段和样式之间切换', (tester) async {
    Future<void> show(String text) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: WenyouMarkdown(data: text)),
      ),
    );
    final plain = find.byKey(const Key('wenyou-markdown-plain-text'));
    for (var pass = 0; pass < 2; pass++) {
      await show('第一行\r\n下一行\r\n\r\n另一段');
      expect(plain, findsOneWidget);
      expect(find.text('第一行\n下一行'), findsOneWidget);
      expect(find.text('另一段'), findsOneWidget);
      await show('/threads/cmsewdo0h000x7qv6aa77ll1v');
      expect(plain, findsNothing);
      expect(find.textContaining('传送门', findRichText: true), findsWidgets);
      await show('段首\n\n\n后文');
      expect(plain, findsNothing);
      expect(
        tester.widget<MarkdownBody>(find.bySubtype<MarkdownBody>()).data,
        '段首\n<br />\n后文',
      );
      await show('上文\n<BR />\n下文');
      expect(
        tester.widget<MarkdownBody>(find.bySubtype<MarkdownBody>()).data,
        '上文\n<br />\n下文',
      );
      await show(
        '<span data-wenyou-color-v1="#D14343">前</span>和<span data-wenyou-color-v1="#2563EB">后</span>',
      );
      expect(plain, findsNothing);
      expect(find.textContaining('前和后', findRichText: true), findsWidgets);
      await show('甲\n===');
      expect(find.textContaining('===', findRichText: true), findsWidgets);
      await show('上一行  \n下一行');
      expect(find.textContaining('下一行', findRichText: true), findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });
}
