import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';
import 'thread_compose_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  final tray = find.byKey(const Key('editor-link-tray'));

  Future<void> shortcut(
    WidgetTester tester, {
    LogicalKeyboardKey key = LogicalKeyboardKey.keyK,
    bool meta = false,
    bool alt = false,
    bool shift = false,
  }) async {
    final modifier = meta
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    if (alt) await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    if (alt) await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  }

  for (final (key, attribute, meta, alt) in [
    (LogicalKeyboardKey.keyB, Attribute.bold, false, false),
    (LogicalKeyboardKey.keyI, Attribute.italic, true, false),
    (LogicalKeyboardKey.keyE, Attribute.inlineCode, false, false),
    (LogicalKeyboardKey.keyX, Attribute.strikeThrough, true, true),
    (LogicalKeyboardKey.digit2, Attribute.h2, false, true),
    (LogicalKeyboardKey.digit3, Attribute.h3, true, true),
  ]) {
    testWidgets('发帖正文使用工具栏快捷键 ${attribute.key} ${attribute.value}', (
      tester,
    ) async {
      final controller = await threadComposePageTestReadyController(
        ThreadComposePageTestMemorySnapshotStore(),
      );
      controller.updateBody('正文');
      await threadComposePageTestPumpPage(tester, controller);
      final editor = tester.widget<QuillEditor>(
        find.byKey(const Key('compose-body')),
      );
      editor.focusNode.requestFocus();
      const selection = TextSelection(baseOffset: 2, extentOffset: 0);
      editor.controller.updateSelection(selection, ChangeSource.local);
      await tester.pumpAndSettle();
      final original = editor.controller.document.toDelta().toJson();
      await shortcut(tester, key: key, meta: meta, alt: alt);
      expect(
        editor.controller.getSelectionStyle().attributes[attribute.key],
        attribute,
      );
      expect(editor.controller.selection, selection);
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
      editor.controller.undo();
      expect(editor.controller.document.toDelta().toJson(), original);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }

  testWidgets('发帖仅在正文聚焦且未合成时响应快捷键，返回格式工具后不抢占菜单', (tester) async {
    final controller = await threadComposePageTestReadyController(
      ThreadComposePageTestMemorySnapshotStore(),
    );
    controller.updateBody('正文');
    await threadComposePageTestPumpPage(tester, controller);
    final editor = tester.widget<QuillEditor>(
      find.byKey(const Key('compose-body')),
    );
    await tester.tap(find.byKey(const Key('compose-title')));
    await tester.pumpAndSettle();
    await shortcut(tester);
    expect(tray, findsNothing);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await shortcut(tester);
    expect(tray, findsNothing);
    editor.focusNode.requestFocus();
    await tester.pumpAndSettle();
    expect(editor.focusNode.hasPrimaryFocus, isTrue);
    editor.controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 2),
      ChangeSource.local,
    );
    await tester.pumpAndSettle();
    final value = editor.controller.plainTextEditingValue;
    final original = editor.controller.document.toDelta().toJson();
    tester.testTextInput.updateEditingValue(
      value.copyWith(composing: const TextRange(start: 0, end: 2)),
    );
    await tester.pump();
    await shortcut(tester);
    expect(tray, findsNothing);
    await shortcut(tester, key: LogicalKeyboardKey.keyB);
    expect(editor.controller.document.toDelta().toJson(), original);
    tester.testTextInput.updateEditingValue(value);
    await tester.pump();
    await shortcut(tester, key: LogicalKeyboardKey.keyU);
    await shortcut(tester, key: LogicalKeyboardKey.digit1);
    await shortcut(tester, key: LogicalKeyboardKey.digit1, alt: true);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altRight);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.keyX), isFalse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altRight);
    // Android 的模拟按键表只认识右 Alt，显式 AltGraph 从硬件事件层注入。
    HardwareKeyboard.instance.handleKeyEvent(
      const KeyDownEvent(
        logicalKey: LogicalKeyboardKey.altGraph,
        physicalKey: PhysicalKeyboardKey.altRight,
        timeStamp: Duration.zero,
      ),
    );
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.keyE), isFalse);
    HardwareKeyboard.instance.handleKeyEvent(
      const KeyUpEvent(
        logicalKey: LogicalKeyboardKey.altGraph,
        physicalKey: PhysicalKeyboardKey.altRight,
        timeStamp: Duration.zero,
      ),
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await shortcut(tester, key: LogicalKeyboardKey.keyL, shift: true);
    expect(editor.controller.document.toDelta().toJson(), original);
    await shortcut(tester);
    expect(tray, findsOneWidget);
    await tester.tap(find.byTooltip('返回格式工具'));
    await tester.pumpAndSettle();
    expect(editor.focusNode.hasPrimaryFocus, isTrue);
    await shortcut(tester);
    expect(tray, findsNothing);
    expect(find.byTooltip('链接'), findsOneWidget);
    await shortcut(tester, key: LogicalKeyboardKey.keyI);
    expect(editor.controller.document.toDelta().toJson(), original);
    expect(editor.controller.document.toPlainText(), '正文\n');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  for (final scenario in ['只读', '禁用', '提交中', '无链接权限', '未绑定']) {
    testWidgets('正文$scenario时不打开链接面板或 Quill 默认弹窗', (tester) async {
      final toolbar = WenyouEditorToolbarController();
      final session = RichEditorSession(
        initialMarkdown: '正文',
        onMarkdownChanged: (_) {},
        onToolbarShortcut: scenario == '未绑定' ? null : toolbar.handleShortcut,
      );
      addTearDown(toolbar.dispose);
      addTearDown(session.dispose);
      session.controller.readOnly = scenario == '只读';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates:
              FlutterQuillLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: QuillEditor(
                    controller: session.controller,
                    focusNode: session.focusNode,
                    scrollController: session.scrollController,
                    config: QuillEditorConfig(
                      customShortcuts: session.clipboardShortcuts,
                      customActions: session.clipboardActions,
                    ),
                  ),
                ),
                WenyouEditorToolbar(
                  toolbarController: toolbar,
                  controller: session.controller,
                  editorFocusNode: session.focusNode,
                  onInsertImage: () async {},
                  onSaveDraft: () async {},
                  enabled: scenario != '禁用',
                  isSubmitting: scenario == '提交中',
                  capabilities: WenyouEditorCapabilities(
                    links: scenario != '无链接权限',
                    inlineStyles: scenario != '无链接权限',
                    headings: scenario != '无链接权限',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      session.focusNode.requestFocus();
      session.controller.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 2),
        ChangeSource.local,
      );
      await tester.pumpAndSettle();
      expect(session.focusNode.hasPrimaryFocus, isTrue);
      final before = session.controller.document.toDelta().toJson();
      await shortcut(tester);
      await shortcut(tester, key: LogicalKeyboardKey.keyB);
      await shortcut(tester, key: LogicalKeyboardKey.digit2, alt: true);
      expect(session.controller.document.toDelta().toJson(), before);
      expect(tray, findsNothing);
      expect(session.controller.document.toPlainText(), '正文\n');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
