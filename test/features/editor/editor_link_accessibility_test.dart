import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/editor_link_toolbar.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  const url = 'https://example.com';
  const original = TextSelection(baseOffset: 3, extentOffset: 0);
  final address = find.widgetWithText(TextField, '链接地址');
  final display = find.widgetWithText(TextField, '显示文字');

  Future<RichEditorSession> open(
    WidgetTester tester,
    double width, {
    bool editing = false,
    double scale = 2,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 740);
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    final session = RichEditorSession(
      initialMarkdown: editing ? '[章节二]($url)' : '章节二',
      onMarkdownChanged: (_) {},
    );
    addTearDown(session.dispose);
    session.controller.updateSelection(original, ChangeSource.local);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: WenyouEditorToolbar(
              controller: session.controller,
              enabled: true,
              onInsertImage: () async {},
              onSaveDraft: () async {},
            ),
          ),
        ),
      ),
    );
    await openToolbarLink(tester);
    return session;
  }

  void checkError(WidgetTester tester, Finder field, String message) {
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    final view = tester.getRect(
      find.byKey(const Key('editor-task-tray-scroll')),
    );
    for (final target in [field, find.text(message)]) {
      final rect = tester.getRect(target);
      expect(rect.top, greaterThanOrEqualTo(view.top - 1));
      expect(rect.bottom, lessThanOrEqualTo(view.bottom + 1));
    }
  }

  for (final width in [320.0, 360.0]) {
    testWidgets('$width 两倍字号完整显示编辑链接和移除操作，撤销恢复反选', (tester) async {
      final session = await open(tester, width, editing: true);
      final title = tester.renderObject<RenderParagraph>(find.text('编辑链接'));
      expect(title.didExceedMaxLines, isFalse, reason: title.size.toString());
      final remove = find.byTooltip('移除链接');
      final size = tester.getSize(remove);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, '章节二');
      session.controller.undo();
      expect(session.controller.selection, original);
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, '[章节二]($url)');
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('$width 字号 $scale 从显示文字完成时定位地址错误，修改后可保存', (tester) async {
        final session = await open(tester, width, scale: scale);
        await tester.enterText(address, 'bad');
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        tester.testTextInput.enterText('新章节');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        checkError(tester, address, '仅支持 HTTP(S) 或 mailto 链接');
        expect(session.controller.selection, original);
        expect(session.controller.document.history.hasUndo, isFalse);
        tester.testTextInput.enterText(url);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('editor-link-insert')));
        await tester.pumpAndSettle();
        expect(await session.flush(), isTrue);
        expect(session.localMarkdown, '[新章节]($url)');
      });
    }
  }

  testWidgets('长地址校验失败，整块输入和错误提示仍可见', (tester) async {
    await open(tester, 320);
    await tester.enterText(address, '$url $url');
    await tester.enterText(display, '新章节');
    await tester.tap(find.byKey(const Key('editor-link-insert')));
    await tester.pumpAndSettle();
    checkError(tester, address, '请只填写一个完整的链接地址');
  });

  testWidgets('显示文字错误后定位到文字框，返回保留反选和原文', (tester) async {
    final session = await open(tester, 320);
    await tester.enterText(
      address,
      'https://wenyou.site/threads/cmsewdo0h000x7qv6aa77ll1v',
    );
    await tester.enterText(display, '错误]名称');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    checkError(tester, display, '传送门名称不能包含 ]');
    await tester.tap(find.byTooltip('返回格式工具'));
    await tester.pumpAndSettle();
    expect(session.controller.selection, original);
    expect(session.controller.document.history.hasUndo, isFalse);
  });

  for (final (width, scale) in [(360.0, 1.0), (600.0, 2.0)]) {
    testWidgets('$width 字号 $scale 保留文字移除操作', (tester) async {
      await open(tester, width, editing: true, scale: scale);
      expect(find.text('移除链接'), findsOneWidget);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text('编辑链接'))
            .didExceedMaxLines,
        isFalse,
      );
    });
  }
}
