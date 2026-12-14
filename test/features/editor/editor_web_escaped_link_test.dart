import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_submission_guard.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_link_target.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/editor_link_toolbar.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  const web = r'https://example.com/read?part=2\&x=abc#q';
  const url = 'https://example.com/read?part=2&x=abc#q';

  RichEditorSession open(String source) {
    final session = RichEditorSession(
      initialMarkdown: source,
      onMarkdownChanged: (_) {},
    );
    addTearDown(session.dispose);
    return session;
  }

  EditorLinkTarget select(RichEditorSession session, String label) {
    final controller = session.controller;
    expect(controller.document.toPlainText(), '前$label后\n');
    controller.updateSelection(
      TextSelection(baseOffset: 1 + label.length, extentOffset: 1),
      ChangeSource.local,
    );
    final target = EditorLinkTarget.capture(controller)!;
    expect(target.blocked, isFalse);
    expect(target.text, label);
    return target;
  }

  for (final (source, label) in [
    ('旧名', '旧名'),
    (r'邮件 \<name@example.org\>', '邮件 <name@example.org>'),
    ('name@example.org', 'name@example.org'),
    ('中文（新版）', '中文（新版）'),
    ('星🌙é', '星🌙é'),
    ('首页#3', '首页#3'),
    ('a & b', 'a & b'),
    ('a+b', 'a+b'),
    ('a (x) b', 'a (x) b'),
    ('👩‍💻', '👩‍💻'),
    ('内部  空格', '内部  空格'),
    ('链接：例子', '链接：例子'),
    ('旧标题', '旧标题'),
    (r'章节 \[二\]', '章节 [二]'),
    (r'\*\*强调\*\*', '**强调**'),
    (r'a\_b | c', 'a_b | c'),
    ('a (x) & b', 'a (x) & b'),
    (r'A\B', r'A\B'),
    (r'A\\B', r'A\B'),
    ('👩‍💻  首页#3', '👩‍💻  首页#3'),
    ('@昵称', '@昵称'),
  ]) {
    test('网页多参数链接保留目标与可见名称，改名后可重开、撤销 $source', () async {
      final session = open('前[$source]($web)后');
      final target = select(session, label);
      expect(target.url, url);
      final before = session.controller.document.toDelta().toJson();
      expect(
        target.apply(session.controller, address: url, display: '新名'),
        isNull,
      );
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, '前[新名]($url)后');
      expect(select(open(session.localMarkdown), '新名').url, url);
      session.controller.undo();
      expect(session.controller.document.toDelta().toJson(), before);
    });
  }

  for (final (destination, expected) in [
    (
      r'https://example.com/?p=1\&copy;=v\&after=true',
      'https://example.com/?p=1&copy;=v&after=true',
    ),
    (
      r'https://example.com/?tag=tea\&amp;coffee\&k=v',
      'https://example.com/?tag=tea&amp;coffee&k=v',
    ),
    (
      r'https://example.com/?entries\[]=a\&entries\[]=b',
      'https://example.com/?entries[]=a&entries[]=b',
    ),
    (
      r'https://example.com/?q=%5B%5D\&entries\[]=b',
      'https://example.com/?q=%5B%5D&entries[]=b',
    ),
    (
      r'mailto:reader@example.com?subject=Hi\&body=ABC',
      'mailto:reader@example.com?subject=Hi&body=ABC',
    ),
    (r'https://example.com/a_b?q=\&x=0&', 'https://example.com/a_b?q=&x=0&'),
    (r'https://example.com/path#p=1\&x=2', 'https://example.com/path#p=1&x=2'),
    (
      r'https://example.com/%E4%B8%AD%20%2F?q=%26\&t=%28%29',
      'https://example.com/%E4%B8%AD%20%2F?q=%26&t=%28%29',
    ),
    ('https://example.com/?a=1&amp;b=2', 'https://example.com/?a=1&b=2'),
  ]) {
    test('地址实体与数组参数只解码一次并保持跨端可读 $destination', () async {
      final session = open('前[条目 \\[二\\]]($destination)后');
      final target = select(session, '条目 [二]');
      expect(target.url, expected);
      expect(
        target.apply(session.controller, address: target.url, display: '新版'),
        isNull,
      );
      expect(await session.flush(), isTrue);
      expect(select(open(session.localMarkdown), '新版').url, expected);
      if (expected.contains('&copy;')) {
        expect(session.localMarkdown, contains(r'\&copy;'));
      }
      if (expected.contains('&amp;')) {
        expect(session.localMarkdown, contains(r'\&amp;'));
      }
    });
  }

  test('单个链接内的混合格式保留一个实体形查询地址', () async {
    const source = r'[**正文**末尾](https://example.com/?q=1\&copy;=x)';
    final session = open(source);
    final controller = session.controller;
    expect(controller.document.toPlainText(), '正文末尾\n');
    expect(
      controller.document.collectStyle(0, 2).attributes['bold']?.value,
      isTrue,
    );
    controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 4),
      ChangeSource.local,
    );
    final target = EditorLinkTarget.capture(controller)!;
    expect(target.url, 'https://example.com/?q=1&copy;=x');
    expect(target.apply(controller, address: target.url), isNull);
    expect(await session.flush(), isTrue);
    final reopened = open(session.localMarkdown).controller;
    expect(reopened.document.toPlainText(), '正文末尾\n');
    expect(
      reopened.document.collectStyle(0, 2).attributes['bold']?.value,
      isTrue,
    );
    reopened.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 4),
      ChangeSource.local,
    );
    expect(EditorLinkTarget.capture(reopened)?.url, target.url);
  });

  test('相邻标签、代码、真实提及与同址链接的转义互不干扰', () async {
    const source =
        r'\([左\\1](https://example.com/?a=1\&b=2)[右\[2\]](https://example.com/?a=1\&b=2)\) `\&` [@同名](/users/user-peer)';
    const expected = 'https://example.com/?a=1&b=2';
    final session = open(source);
    final controller = session.controller;
    expect(controller.document.toPlainText(), startsWith(r'(左\1右[2]) \& '));
    for (final (start, end, name) in [(1, 4, r'左\1'), (4, 8, '右[2]')]) {
      controller.updateSelection(
        TextSelection(baseOffset: end, extentOffset: start),
        ChangeSource.local,
      );
      final target = EditorLinkTarget.capture(controller)!;
      expect(target.url, expected);
      expect(target.text, name);
    }
    expect(
      controller.document.toDelta().operations.any(
        (op) =>
            op.data is Map &&
            (op.data as Map).containsKey(MarkdownDeltaCodec.mentionEmbed),
      ),
      isTrue,
    );
    expect(await session.flush(), isTrue);
    expect(session.localMarkdown, contains('[@同名](/users/user-peer)'));
  });

  testWidgets('网页链接在阅读、工具栏编辑与重开中使用同一地址', (tester) async {
    const source =
        r'前[章节 \[二\] (A)](https://example.com/a%28b%29?x=1\&y=2\&z=3#q)后';
    const href = 'https://example.com/a%28b%29?x=1&y=2&z=3#q';
    Future<void> read(String markdown, String text) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: WenyouMarkdown(data: markdown)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(text, findRichText: true), findsOneWidget);
    }

    await read(source, '前章节 [二] (A)后');
    final session = open(source);
    await pumpLinkEditor(tester, session);
    expect(select(session, '章节 [二] (A)').url, href);
    await openToolbarLink(tester);
    final address = find.widgetWithText(TextField, '链接地址');
    expect(tester.widget<TextField>(address).controller!.text, href);
    await tester.enterText(find.widgetWithText(TextField, '显示文字'), '新版');
    await tester.tap(find.byKey(const Key('editor-link-insert')));
    await tester.pumpAndSettle();
    expect(await session.flush(), isTrue);
    await read(session.localMarkdown, '前新版后');
    expect(select(open(session.localMarkdown), '新版').url, href);
  });

  test('反斜杠转义不激活危险协议、代码或字面链接', () {
    const unsafe = r'[点此](javascript\:bad?x=1\&y=2)';
    expect(
      () => MarkdownSubmissionGuard.validate(unsafe),
      throwsA(isA<MarkdownCodecException>()),
    );
    for (final source in [unsafe, '`[代码]($web)`', '\\[字面\\]($web)']) {
      final delta = MarkdownDeltaCodec.decode(source).delta;
      expect(
        delta.operations.where((op) => op.attributes?['link'] != null),
        isEmpty,
      );
    }
  });
}
