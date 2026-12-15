import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/editor_link_toolbar.dart';
import '../../support/inline_combination_assertions.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  const url = 'https://example.com/a';
  const portal = '/threads/cmsewdo0h000x7qv6aa77ll1v';
  final address = find.widgetWithText(TextField, '链接地址');
  final display = find.widgetWithText(TextField, '显示文字');
  final confirm = find.byKey(const Key('editor-link-insert'));

  Future<RichEditorSession> open(
    WidgetTester tester,
    String source,
    int base, [
    int? extent,
  ]) async {
    final session = RichEditorSession(
      initialMarkdown: source,
      onMarkdownChanged: (_) {},
    );
    addTearDown(session.dispose);
    session.controller.updateSelection(
      TextSelection(baseOffset: base, extentOffset: extent ?? base),
      ChangeSource.local,
    );
    await pumpLinkEditor(tester, session);
    await openToolbarLink(tester);
    return session;
  }

  for (final (kind, newline) in [('LF', '\n'), ('CRLF', '\r\n')]) {
    for (final multiple in [false, true]) {
      testWidgets('粘贴换行地址 $kind 多网址=$multiple', (tester) async {
        final session = await open(tester, '前后', 1);
        final paste = multiple
            ? [url, 'https://example.com/b'].join(newline)
            : ['分享', url, '查看'].join(newline);
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async =>
              call.method == 'Clipboard.getData' ? {'text': paste} : null,
        );
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        final field = tester.state<EditableTextState>(
          find.descendant(of: address, matching: find.byType(EditableText)),
        );
        await field.pasteText(SelectionChangedCause.toolbar);
        await tester.pumpAndSettle();
        final actual = tester.widget<TextField>(address).controller!.text;
        expect(actual, paste.replaceAll(newline, ' '));
        if (multiple) {
          await tester.tap(confirm);
          await tester.pumpAndSettle();
          expect(
            session.controller.document.toPlainText(),
            '前后\n',
            reason: actual,
          );
          expect(find.text('请只填写一个完整的链接地址'), findsOneWidget);
          expect(session.controller.document.history.hasUndo, isFalse);
        } else {
          expect(find.text('将使用链接：$url'), findsOneWidget, reason: actual);
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pumpAndSettle();
          tester.testTextInput.enterText('分享内容');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          expect(await session.flush(), isTrue);
          expect(session.localMarkdown, '前[分享内容]($url)后');
        }
      });
    }
  }

  for (final (input, expected) in [
    ('分享 $url 查看', url),
    ('mailto:a@example.com', 'mailto:a@example.com'),
    ('https://wenyou.site$portal', portal),
  ]) {
    testWidgets('只填地址即插入，使用有效地址或传送门 $input', (tester) async {
      final session = await open(tester, '前后', 1);
      expect(find.text('插入链接'), findsOneWidget);
      expect(tester.widget<TextField>(address).keyboardType, TextInputType.url);
      expect(tester.widget<TextField>(address).focusNode!.hasFocus, isTrue);
      expect(
        tester.widget<TextField>(display).decoration!.hintText,
        '留空使用链接地址',
      );
      await tester.enterText(address, input);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(await session.flush(), isTrue, reason: session.codecFailure);
      if (expected == portal) {
        expect(session.localMarkdown, '前[传送门]($portal)后');
      } else {
        final decoded = MarkdownDeltaCodec.decode(session.localMarkdown).delta;
        final doc = Document.fromDelta(decoded);
        addTearDown(doc.close);
        expect(doc.toPlainText(), '前$expected后\n');
        expect(
          doc.collectStyle(1, expected.length).attributes['link']?.value,
          expected,
        );
      }
      session.controller.undo();
      expect(session.controller.document.toPlainText(), '前后\n');
      expect(await session.flush(), isTrue);
    });
  }

  for (final editing in [false, true]) {
    testWidgets('地址下一项可直接替换预填名称，编辑外链=$editing', (tester) async {
      final source = editing ? '前[旧名]($url)后' : '前旧名后';
      final session = await open(tester, source, 3, 1);
      const target = 'https://example.com/b';
      await tester.enterText(address, target);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      final name = tester.widget<TextField>(display);
      expect(name.focusNode!.hasFocus, isTrue);
      final value = name.controller!.value;
      expect(value.selection.textInside(value.text), '旧名');
      expect(session.controller.document.history.hasUndo, isFalse);
      tester.testTextInput.updateEditingValue(
        value.replaced(value.selection, '新名'),
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, '前[新名]($target)后');
      session.controller.undo();
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, source);
    });
  }

  testWidgets('改过显示文字再修正地址，下一项不重新选中已写好的名称', (tester) async {
    final session = await open(tester, '前旧名后', 1, 3);
    await tester.enterText(display, '新名称');
    await tester.enterText(address, url);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    final name = tester.widget<TextField>(display);
    expect(name.focusNode!.hasFocus, isTrue);
    expect(name.controller!.text, '新名称');
    expect(name.controller!.selection.isCollapsed, isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(await session.flush(), isTrue);
    expect(session.localMarkdown, '前[新名称]($url)后');
  });

  testWidgets('360dp 地址自动聚焦，下一项输入中文、表情和字面符号后完成', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final session = await open(tester, '', 0);
    expect(
      tester.getTopLeft(address).dy,
      lessThan(tester.getTopLeft(display).dy),
    );
    expect(tester.testTextInput.isVisible, isTrue);
    tester.testTextInput.enterText(url);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    const label = '甲 🌸 [乙] *丙*';
    tester.testTextInput.enterText('  $label  ');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(await session.flush(), isTrue, reason: session.codecFailure);
    expect(
      session.controller.selection,
      TextSelection.collapsed(offset: label.length),
    );
    final decoded = MarkdownDeltaCodec.decode(session.localMarkdown).delta;
    expect(Document.fromDelta(decoded).toPlainText(), '$label\n');
    expect(decoded.operations.first.attributes?['link'], url);
    expect(decoded.operations.first.attributes?['italic'], isNull);
  });

  testWidgets('未改名保留格式，整条外链改址时清空名称仍保留原文，移除仅去链接', (tester) async {
    final session = await open(tester, '甲**乙**丙', 3, 0);
    final controller = session.controller;
    expect(tester.widget<TextField>(display).controller!.text, '甲乙丙');
    await tester.enterText(address, url);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(await session.flush(), isTrue);
    void checkMarks(String? target) {
      final nodes = md.Document(
        extensionSet: md.ExtensionSet.gitHubFlavored,
        encodeHtml: false,
      ).parseLines(session.localMarkdown.split('\n'));
      expect(inlineReadingUnits(nodes), [
        for (final char in '甲乙丙'.split(''))
          {
            'text': char,
            'marks': {if (char == '乙') 'bold': true, 'link': ?target},
          },
      ]);
      final decoded = MarkdownDeltaCodec.decode(session.localMarkdown).delta;
      final doc = Document.fromDelta(decoded);
      addTearDown(doc.close);
      expect(doc.toPlainText(), '甲乙丙\n');
      for (var i = 0; i < 3; i++) {
        final attributes = doc.collectStyle(i, 1).attributes;
        expect(attributes['link']?.value, target);
        expect(attributes['bold']?.value == true, i == 1);
      }
    }

    checkMarks(url);
    expect(controller.selection, const TextSelection.collapsed(offset: 3));
    controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 3),
      ChangeSource.local,
    );
    await openToolbarLink(tester);
    expect(find.text('编辑链接'), findsOneWidget);
    expect(tester.widget<TextField>(address).controller!.text, url);
    expect(tester.widget<TextField>(display).controller!.text, '甲乙丙');
    await tester.enterText(address, '$url/b');
    await tester.enterText(display, '');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(await session.flush(), isTrue);
    checkMarks('$url/b');
    const cursor = TextSelection.collapsed(offset: 1);
    controller.updateSelection(cursor, ChangeSource.local);
    await openToolbarLink(tester);
    await tester.enterText(display, '忽略未提交修改');
    await tester.tap(find.text('移除链接'));
    await tester.pumpAndSettle();
    expect(await session.flush(), isTrue);
    checkMarks(null);
    controller.undo();
    expect(controller.selection, cursor);
    expect(await session.flush(), isTrue);
    checkMarks('$url/b');
    controller.redo();
    expect(await session.flush(), isTrue);
    checkMarks(null);
  });

  for (final (name, source, start, end, expected) in [
    ('整个链接', '前[甲乙丙丁]($url)后', 1, 5, '前[加]($url)后'),
    ('链接后半段', '前[甲乙丙丁]($url)后', 3, 5, '前[甲乙加]($url)后'),
    ('链接末尾之外', '前[甲乙丙丁]($url)后', 5, 5, '前[甲乙丙丁]($url)加后'),
    ('相邻链接交界处', '前[甲乙]($url)[丙丁]($url)后', 3, 3, '前[甲乙]($url)加[丙丁]($url)后'),
    ('跨相邻链接', '前[甲乙]($url)[丙丁]($url)后', 2, 4, '前[甲]($url)加[丁]($url)后'),
  ]) {
    testWidgets('连续组词替换$name，选词与撤销均保留链接范围', (tester) async {
      final session = RichEditorSession(
        initialMarkdown: source,
        onMarkdownChanged: (_) {},
      );
      addTearDown(session.dispose);
      await pumpLinkEditor(tester, session);
      final controller = session.controller;
      session.focusNode.requestFocus();
      await tester.pumpAndSettle();
      controller.updateSelection(
        TextSelection(baseOffset: end, extentOffset: start),
        ChangeSource.local,
      );
      await tester.pump();
      final before = controller.document.toPlainText();
      for (final text in ['j', 'ji', 'jia', '加']) {
        final cursor = start + text.length;
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: before.replaceRange(start, end, text),
            selection: TextSelection.collapsed(offset: cursor),
            composing: text == '加'
                ? TextRange.empty
                : TextRange(start: start, end: cursor),
          ),
        );
        await tester.pump(const Duration(milliseconds: 48));
      }
      expect(await session.flush(), isTrue, reason: session.codecFailure);
      expect(session.localMarkdown, expected);
      controller.undo();
      await tester.pump();
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, source);
      controller.redo();
      await tester.pump();
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, expected);
    });
  }

  testWidgets('相邻同址外链分开编辑，交界处新增，不误改两侧', (tester) async {
    final session = await open(tester, '[甲乙]($url)[丙丁]($url)', 1);
    expect(tester.widget<TextField>(display).controller!.text, '甲乙');
    await tester.enterText(display, '新名');
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    await openToolbarLink(tester);
    expect(find.text('插入链接'), findsOneWidget);
    expect(tester.widget<TextField>(address).controller!.text, '');
    await tester.enterText(address, url);
    await tester.enterText(display, '中');
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(await session.flush(), isTrue, reason: session.codecFailure);
    expect(session.localMarkdown, '[新名]($url)[中]($url)[丙丁]($url)');
    session.controller.replaceText(
      3,
      0,
      '续',
      const TextSelection.collapsed(offset: 4),
    );
    expect(await session.flush(), isTrue);
    expect(session.localMarkdown, '[新名]($url)[中]($url)续[丙丁]($url)');
  });

  testWidgets('返回、原选区过期都不写入', (tester) async {
    final session = await open(tester, '[甲乙]($url)丙', 1);
    final controller = session.controller;
    await tester.enterText(display, '新名');
    await tester.tap(find.byTooltip('返回格式工具'));
    await tester.pumpAndSettle();
    expect(controller.selection, const TextSelection.collapsed(offset: 1));
    await tester.tap(find.byTooltip('链接'));
    await tester.pumpAndSettle();
    controller.updateSelection(
      const TextSelection.collapsed(offset: 3),
      ChangeSource.local,
    );
    await tester.tap(find.text('移除链接'));
    await tester.pumpAndSettle();
    expect(find.text('正文已发生变化，请重新选择文字'), findsOneWidget);
    expect(controller.document.history.hasUndo, isFalse);
    expect(await session.flush(), isTrue);
    expect(session.localMarkdown, '[甲乙]($url)丙');
  });

  for (final target in [url, portal]) {
    testWidgets('选区首尾空格保留在链接之外 $target', (tester) async {
      final session = await open(tester, '前 旧名 后', 1, 5);
      await tester.enterText(
        address,
        target == portal ? 'https://wenyou.site$portal' : url,
      );
      if (target == portal) {
        await tester.enterText(display, '错误]名称');
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(find.text('传送门名称不能包含 ]'), findsOneWidget);
        expect(session.controller.document.toPlainText(), '前 旧名 后\n');
      }
      await tester.enterText(display, target == portal ? '' : '  旧名  ');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(await session.flush(), isTrue, reason: session.codecFailure);
      expect(session.localMarkdown, '前 [旧名]($target) 后');
    });
  }

  for (final (href, base, extent) in [
    ('/users/user-peer', 2, 2),
    ('/users/user-peer?identityMode=ACCOUNT', 3, 1),
    ('/users/user-peer?rpIdentityId=c00000000000000000000000b', 2, 2),
    ('https://wenyou.site$portal', 1, 3),
  ]) {
    testWidgets('链接面板不改写站内目标 $href', (tester) async {
      final session = RichEditorSession(
        initialMarkdown: '',
        onMarkdownChanged: (_) {},
      );
      addTearDown(session.dispose);
      final controller = session.controller;
      // 普通站内链接可由旧正文解码为文本标记，并非提及或传送门原子。
      controller.document = Document.fromJson([
        {'insert': '前'},
        {
          'insert': '同名',
          'attributes': {'link': href},
        },
        {'insert': '后\n'},
      ]);
      final selection = TextSelection(baseOffset: base, extentOffset: extent);
      controller.updateSelection(selection, ChangeSource.local);
      final original = controller.document.toDelta().toJson();
      await pumpLinkEditor(tester, session);
      await openToolbarLink(tester);
      expect(address, findsNothing);
      expect(find.text('移除链接'), findsNothing);
      expect(find.text('请选择普通文字或整条外链'), findsOneWidget);
      expect(controller.document.toDelta().toJson(), original);
      expect(controller.selection, selection);
      expect(controller.document.history.hasUndo, isFalse);
    });
  }

  for (final (source, start, end) in [
    ('前  后', 1, 3),
    ('[甲乙]($url)丙', 1, 2),
    ('[甲乙]($url)丙', 0, 3),
    ('前[@小明](/users/user-1)后', 0, 3),
    ('`代码`', 0, 2),
    ('`代码`', 1, 1),
  ]) {
    testWidgets('纯空白、部分链接、混合选区及代码保持原文 $source $start-$end', (tester) async {
      final session = await open(tester, source, start, end);
      expect(find.text('请选择普通文字或整条外链'), findsOneWidget);
      expect(address, findsNothing);
      expect(session.controller.document.history.hasUndo, isFalse);
    });
  }

  for (final target in [
    'https://example.com/a',
    '/threads/cmsewdo0h000x7qv6aa77ll1v',
  ]) {
    testWidgets('选区改名只替换原文，保存重开和一步撤销 $target', (tester) async {
      final session = RichEditorSession(
        initialMarkdown: '前旧名后',
        onMarkdownChanged: (_) {},
      );
      addTearDown(session.dispose);
      final controller = session.controller;
      const selection = TextSelection(baseOffset: 3, extentOffset: 1);
      controller.updateSelection(selection, ChangeSource.local);
      await pumpLinkEditor(tester, session);
      final portal = target.startsWith('/');
      final url = portal ? 'https://wenyou.site$target' : target;
      await insertToolbarLink(tester, ' 新名字 ', ' $url ');
      final expected = '前[新名字]($target)后';
      expect(await session.flush(), isTrue, reason: session.codecFailure);
      expect(session.localMarkdown, expected);
      expect(
        controller.selection,
        TextSelection.collapsed(offset: portal ? 2 : 4),
      );
      final reopened = RichEditorSession(
        initialMarkdown: session.localMarkdown,
        onMarkdownChanged: (_) {},
      );
      addTearDown(reopened.dispose);
      expect(
        reopened.controller.document.toPlainText(),
        portal ? '前\uFFFC后\n' : '前新名字后\n',
      );
      expect(await reopened.flush(), isTrue);
      expect(reopened.localMarkdown, expected);
      controller.undo();
      expect(controller.document.toPlainText(), '前旧名后\n');
      expect(controller.selection, selection);
      controller.redo();
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, expected);
      final offset = controller.selection.start;
      controller.replaceText(
        offset,
        0,
        '续',
        TextSelection.collapsed(offset: offset + 1),
      );
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, '前[新名字]($target)续后');
    });
  }
}
