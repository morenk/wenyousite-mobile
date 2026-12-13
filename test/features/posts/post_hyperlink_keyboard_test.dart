import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/editor_link_toolbar.dart';
import 'post_replies_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  const selection = TextSelection(baseOffset: 3, extentOffset: 1);
  const url = 'https://example.com';
  final tray = find.byKey(const Key('editor-link-tray'));
  final sheet = find.byKey(const Key('post-composer-sheet'));
  final address = find.widgetWithText(TextField, '链接地址');
  final display = find.widgetWithText(TextField, '显示文字');
  final confirm = find.byKey(const Key('editor-link-insert'));

  Future<QuillEditor> editReply(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(380, 880);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = await postRepliesPageTestPostContainer(
      PostRepliesPageTestFakePostRepository(),
      userId: 'author-1',
    );
    addTearDown(container.dispose);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
    await postRepliesPageTestPumpUi(tester);
    await postRepliesPageTestLongPressPostMetadata(tester, 'reply-own');
    await postRepliesPageTestPumpUi(tester);
    await tester.tap(find.byKey(const Key('post-card-action-reply-own-edit')));
    await postRepliesPageTestPumpUi(tester);
    await postRepliesPageTestReplaceComposerText(tester, '前旧名后');
    await postRepliesPageTestPumpUi(tester);
    final editor = tester.widget<QuillEditor>(
      find.byKey(const Key('post-composer-body')),
    );
    editor.controller.updateSelection(selection, ChangeSource.local);
    await tester.pump();
    return editor;
  }

  Future<void> shortcut(
    WidgetTester tester,
    LogicalKeyboardKey modifier,
  ) async {
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(modifier);
    await postRepliesPageTestPumpUi(tester);
  }

  for (final key in [
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.metaLeft,
  ]) {
    testWidgets('回复正文 ${key.debugName} + K 从反选打开链接面板，保存后一步撤销', (tester) async {
      final editor = await editReply(tester);
      expect(editor.focusNode.hasFocus, isTrue);
      await shortcut(tester, key);
      expect(tray, findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.widget<TextField>(display).controller!.text, '旧名');
      expect(tester.widget<TextField>(address).focusNode!.hasFocus, isTrue);
      tester.testTextInput.enterText(url);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(display).focusNode!.hasFocus, isTrue);
      tester.testTextInput.enterText('新名字');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await postRepliesPageTestPumpUi(tester);
      expect(editor.controller.document.toPlainText(), '前新名字后\n');
      editor.controller.undo();
      expect(editor.controller.document.toPlainText(), '前旧名后\n');
      expect(editor.controller.selection, selection);
    });
  }

  for (final field in ['链接地址', '显示文字']) {
    testWidgets('回复链接 $field 按 Esc 只取消链接并回正文', (tester) async {
      final editor = await editReply(tester);
      await openToolbarLink(tester);
      await tester.enterText(find.widgetWithText(TextField, field), '取消');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await postRepliesPageTestPumpUi(tester);
      expect(tray, findsNothing);
      expect(sheet, findsOneWidget);
      expect(editor.focusNode.hasFocus, isTrue);
      expect(editor.controller.selection, selection);
      expect(editor.controller.document.toPlainText(), '前旧名后\n');
    });
  }

  testWidgets('回复链接多行显示文字粘贴保留分隔', (tester) async {
    final editor = await editReply(tester);
    await openToolbarLink(tester);
    await tester.enterText(address, url);
    await tester.enterText(display, '旧一\r\n二\n\n三');
    expect(tester.widget<TextField>(display).controller!.text, '旧一 二 三');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await postRepliesPageTestPumpUi(tester);
    expect(editor.controller.document.toPlainText(), '前旧一 二 三后\n');
  });

  for (final action in ['地址插入', '地址下一项', '名称插入', '名称完成', '改名保存', '移除链接']) {
    testWidgets('回复链接合成中阻止$action，提交候选字后可继续', (tester) async {
      final editor = await editReply(tester);
      final controller = editor.controller;
      final editing = action == '改名保存' || action == '移除链接';
      if (editing) controller.formatText(1, 2, const LinkAttribute(url));
      final before = controller.document.toDelta().toJson();
      await openToolbarLink(tester);
      final typingUrl = action.startsWith('地址');
      final field = typingUrl ? address : display;
      await tester.enterText(address, url);
      await tester.showKeyboard(field);
      final text = typingUrl ? '$url/xinm' : 'xinm';
      final value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
        composing: TextRange(start: text.length - 4, end: text.length),
      );
      tester.testTextInput.updateEditingValue(value);
      await tester.pump();
      if (action == '名称完成') {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      } else if (action == '地址下一项') {
        await tester.testTextInput.receiveAction(TextInputAction.next);
      } else {
        await tester.tap(action == '移除链接' ? find.text('移除链接') : confirm);
      }
      await postRepliesPageTestPumpUi(tester);
      expect(tray, findsOneWidget);
      expect(controller.document.toDelta().toJson(), before);
      final input = tester.widget<TextField>(field);
      expect(input.focusNode!.hasFocus, isTrue);
      expect(input.controller!.value.composing, value.composing);
      tester.testTextInput.enterText(typingUrl ? url : '新名');
      await tester.pump();
      await tester.tap(confirm);
      await postRepliesPageTestPumpUi(tester);
      expect(tray, findsNothing);
      expect(
        controller.document.toPlainText(),
        typingUrl ? '前旧名后\n' : '前新名后\n',
      );
    });
  }
}
