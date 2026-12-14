import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final source in const [
    '普通',
    '前[@同名](/users/u1)',
    '[@同名](/users/u1)',
    '前[网址](https://example.com/a)',
  ]) {
    for (final reversed in [false, true]) {
      test('快速输入 x 后选中删除可独立撤销和重做 $source 反选 $reversed', () async {
        final s = _session(source);
        final c = s.controller;
        final before = c.document.toDelta();
        final end = c.selection.start;
        _type(c, 'x');
        final typed = c.document.toDelta();
        final selected = TextSelection(
          baseOffset: reversed ? end + 1 : end,
          extentOffset: reversed ? end : end + 1,
        );
        c.updateSelection(selected, ChangeSource.local);
        final after = TextSelection.collapsed(offset: end);
        c.replaceText(end, 1, '', after);
        expect(c.document.toDelta(), before);
        c.undo();
        expect(c.document.toDelta(), typed);
        expect(c.selection, selected);
        c.undo();
        expect(c.document.toDelta(), before);
        expect(c.selection, after);
        expect(c.hasUndo, isFalse);
        c.redo();
        expect(c.document.toDelta(), typed);
        c.redo();
        expect(c.document.toDelta(), before);
        expect(c.selection, after);
        expect(await s.flush(), isTrue);
        expect(s.localMarkdown, source);
      });
    }
  }

  test('相邻链接间选中删除，后续输入也可单独撤销', () async {
    const source = '[左](https://example.com/a)[右](https://example.com/b)';
    final s = _session(source);
    final c = s.controller;
    final before = c.document.toDelta();
    c.updateSelection(
      const TextSelection.collapsed(offset: 1),
      ChangeSource.local,
    );
    _type(c, 'x');
    final typed = c.document.toDelta();
    const selected = TextSelection(baseOffset: 2, extentOffset: 1);
    c.updateSelection(selected, ChangeSource.local);
    c.replaceText(1, 1, '', const TextSelection.collapsed(offset: 1));
    _type(c, '续');
    final continued = c.document.toDelta();
    c.undo();
    expect(c.document.toDelta(), before);
    c.undo();
    expect(c.document.toDelta(), typed);
    expect(c.selection, selected);
    c.redo();
    c.redo();
    expect(c.document.toDelta(), continued);
    expect(await s.flush(), isTrue);
    expect(s.localMarkdown, contains('https://example.com/a'));
    expect(s.localMarkdown, contains('https://example.com/b'));
  });

  test('用块图片替换选区时，内部删除仍和插图一起撤销', () {
    final s = _session('替换我');
    final c = s.controller;
    const selected = TextSelection(baseOffset: 3, extentOffset: 0);
    c.updateSelection(selected, ChangeSource.local);
    s.insertBlockImage(url: 'https://cdn.example.com/image.png');
    final inserted = c.document.toDelta();
    expect(
      s.localMarkdown,
      contains('![图片](https://cdn.example.com/image.png)'),
    );
    c.undo();
    expect(c.document.toPlainText(), '替换我\n');
    expect(c.selection, selected);
    expect(c.hasUndo, isFalse);
    c.redo();
    expect(c.document.toDelta(), inserted);
  });

  test('连打和折叠光标连续退格保留原生分组', () {
    final c = _session('甲乙丙').controller;
    for (final end in [2, 1]) {
      c.replaceText(end, 1, '', TextSelection.collapsed(offset: end));
    }
    expect(c.document.toPlainText(), '甲\n');
    c.undo();
    expect(c.document.toPlainText(), '甲乙丙\n');
    expect(c.hasUndo, isFalse);
    _type(c, 'a');
    _type(c, 'b');
    c.undo();
    expect(c.document.toPlainText(), '甲乙丙\n');
    expect(c.hasUndo, isFalse);
  });

  test('删除范围只覆盖部分选区时不拆分原生历史', () {
    final c = _session('甲').controller;
    _type(c, 'ab');
    c.updateSelection(
      const TextSelection(baseOffset: 1, extentOffset: 3),
      ChangeSource.local,
    );
    c.replaceText(2, 1, '', const TextSelection.collapsed(offset: 2));
    expect(c.document.toPlainText(), '甲a\n');
    c.undo();
    expect(c.document.toPlainText(), '甲\n');
    expect(c.hasUndo, isFalse);
  });

  for (final key in [LogicalKeyboardKey.backspace, LogicalKeyboardKey.delete]) {
    testWidgets('物理键 ${key.keyLabel} 删除反向选区后恢复输入和选区', (tester) async {
      final s = _session('前后');
      await _pump(tester, s);
      final c = s.controller;
      c.updateSelection(
        const TextSelection.collapsed(offset: 1),
        ChangeSource.local,
      );
      _type(c, '选我');
      const selected = TextSelection(baseOffset: 3, extentOffset: 1);
      c.updateSelection(selected, ChangeSource.local);
      await tester.pump();
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(c.document.toPlainText(), '前后\n');
      c.undo();
      expect(c.document.toPlainText(), '前选我后\n');
      expect(c.selection, selected);
      c.redo();
      expect(c.document.toPlainText(), '前后\n');
      await tester.pumpWidget(const SizedBox.shrink());
      expect(await s.flush(), isTrue);
    });
  }

  testWidgets('软键盘输入、反选并删除后可恢复文字和方向', (tester) async {
    final s = _session('甲');
    await _pump(tester, s);
    final c = s.controller;
    const selected = TextSelection(baseOffset: 2, extentOffset: 1);
    await _sendInput(tester, c, const [
      TextEditingValue(
        text: '甲x\n',
        selection: TextSelection.collapsed(offset: 2),
      ),
      TextEditingValue(text: '甲x\n', selection: selected),
      TextEditingValue(
        text: '甲\n',
        selection: TextSelection.collapsed(offset: 1),
      ),
    ]);
    c.undo();
    expect(c.document.toPlainText(), '甲x\n');
    expect(c.selection, selected);
    c.redo();
    expect(c.document.toPlainText(), '甲\n');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(await s.flush(), isTrue);
  });

  testWidgets('组词期间删除选中的拼音后继续选词，撤销不会恢复中间拼音', (tester) async {
    final s = _session('甲');
    await _pump(tester, s);
    final c = s.controller;
    await _sendInput(tester, c, const [
      TextEditingValue(
        text: '甲nx\n',
        selection: TextSelection(baseOffset: 2, extentOffset: 3),
        composing: TextRange(start: 1, end: 3),
      ),
      TextEditingValue(
        text: '甲n\n',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 1, end: 2),
      ),
      TextEditingValue(
        text: '甲你\n',
        selection: TextSelection.collapsed(offset: 2),
      ),
    ]);
    c.undo();
    expect(c.document.toPlainText(), '甲\n');
    expect(c.hasUndo, isFalse);
    c.redo();
    expect(c.document.toPlainText(), '甲你\n');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(await s.flush(), isTrue);
  });
}

RichEditorSession _session(String source) {
  final session = RichEditorSession(
    initialMarkdown: source,
    initialSelection: RichEditorSelectionPlacement.end,
    onMarkdownChanged: (_) {},
  );
  addTearDown(session.dispose);
  return session;
}

void _type(QuillController controller, String text) {
  final start = controller.selection.start;
  controller.replaceText(
    start,
    0,
    text,
    TextSelection.collapsed(offset: start + text.length),
  );
}

Future<void> _sendInput(
  WidgetTester tester,
  QuillController controller,
  List<TextEditingValue> values,
) async {
  for (final value in values) {
    tester.testTextInput.updateEditingValue(value);
    await tester.pump();
    expect(controller.document.toPlainText(), value.text);
    expect(controller.selection, value.selection);
  }
}

Future<void> _pump(WidgetTester tester, RichEditorSession session) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: FlutterQuillLocalizations.localizationsDelegates,
      home: Scaffold(
        body: QuillEditor(
          controller: session.controller,
          focusNode: session.focusNode,
          scrollController: session.scrollController,
          config: QuillEditorConfig(
            customShortcuts: session.clipboardShortcuts,
            customActions: session.clipboardActions,
          ),
        ),
      ),
    ),
  );
  session.focusNode.requestFocus();
  await tester.pumpAndSettle();
}
