import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_alignment.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_clipboard.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_format_policy.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/editor_test_paste.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final commands = <String, FutureOr<void> Function(RichEditorSession)>{
    for (final mark in const [
      Attribute.bold,
      Attribute.italic,
      Attribute.strikeThrough,
      Attribute.inlineCode,
      Attribute.blockQuote,
    ])
      mark.key: (s) => WenyouEditorFormatPolicy.toggle(s.controller, mark),
    '标题': (s) => WenyouEditorFormatPolicy.applyHeading(s.controller, 2),
    '对齐': (s) => WenyouEditorFormatPolicy.applyAlignment(
      s.controller,
      WenyouTextAlignment.center,
    ),
    '分隔线': (s) => s.insertHorizontalRule(),
    '粘贴': (s) async => expect(await pasteEditorClipboard(s.controller), isTrue),
    '剪切': (s) async => expect(await s.copySelection(cut: true), isTrue),
    '表情': (s) => s.insertSticker(
      selection: s.controller.selection,
      assetId: 'cm1234567890123456789012',
      url: 'https://cdn.example.com/sticker.webp',
    ),
  };
  for (final command in commands.entries) {
    test('快速输入与${command.key}分别撤销和重做，恢复反选方向', () async {
      final s = RichEditorSession(
        initialMarkdown: '前后',
        onMarkdownChanged: (_) {},
        readClipboardText: () async => '粘贴',
        writeClipboardText: (text) async {},
        clipboardStore: WenyouEditorClipboardStore(),
      );
      addTearDown(s.dispose);
      final c = s.controller;
      final original = c.document.toDelta();
      c.replaceText(1, 0, '选我', const TextSelection.collapsed(offset: 3));
      const selection = TextSelection(baseOffset: 3, extentOffset: 1);
      c.updateSelection(selection, ChangeSource.local);
      final typed = c.document.toDelta();
      await command.value(s);
      final applied = c.document.toDelta();
      final after = c.selection;
      expect(applied, isNot(typed));
      final caret = TextSelection.collapsed(offset: after.end);
      c.updateSelection(caret, ChangeSource.local);
      c.replaceText(
        caret.start,
        0,
        '续',
        TextSelection.collapsed(offset: caret.start + 1),
      );
      final continued = c.document.toDelta();
      final end = c.selection;
      expect(c.document.history.stack.undo, hasLength(3));
      c.undo();
      expect(c.document.toDelta(), applied);
      expect(c.selection, caret);
      c.undo();
      expect(c.document.toDelta(), typed);
      expect(c.selection, selection);
      c.undo();
      expect(c.document.toDelta(), original);
      expect(c.hasUndo, isFalse);
      c.redo();
      expect(c.document.toDelta(), typed);
      c.redo();
      expect(c.document.toDelta(), applied);
      expect(c.selection, after);
      c.redo();
      expect(c.document.toDelta(), continued);
      expect(c.selection, end);
      expect(await s.flush(), isTrue, reason: s.codecFailure);
    });
  }

  test('连续输入仍合并，折叠光标的开关不增加空的撤销步骤', () async {
    final s = RichEditorSession(initialMarkdown: '', onMarkdownChanged: (_) {});
    addTearDown(s.dispose);
    final c = s.controller;
    c.replaceText(0, 0, '甲', const TextSelection.collapsed(offset: 1));
    c.replaceText(1, 0, '乙', const TextSelection.collapsed(offset: 2));
    WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
    expect(c.document.history.stack.undo, hasLength(1));
    expect(c.getSelectionStyle().attributes['bold']?.value, true);
    c.replaceText(2, 0, '丙', const TextSelection.collapsed(offset: 3));
    c.replaceText(3, 0, '丁', const TextSelection.collapsed(offset: 4));
    expect(c.document.toPlainText(), '甲乙丙丁\n');
    expect(c.document.collectStyle(2, 2).attributes['bold']?.value, true);
    expect(await s.flush(), isTrue);
    c.undo();
    expect(c.document.toPlainText(), '甲乙\n');
    c.undo();
    expect(c.document.toPlainText(), '\n');
    expect(c.hasUndo, isFalse);
  });

  test('空行切换标题时保留光标待输入的斜体并同步原生控制器状态', () {
    final c = QuillController.basic();
    addTearDown(c.dispose);
    WenyouEditorFormatPolicy.toggle(c, Attribute.italic);
    for (final level in [2, 3, 0]) {
      WenyouEditorFormatPolicy.applyHeading(c, level);
      final attrs = c.getSelectionStyle().attributes;
      expect(attrs['header']?.value, level == 0 ? null : level);
      expect(attrs['italic']?.value, isTrue);
    }
    c.replaceText(0, 0, '甲', const TextSelection.collapsed(offset: 1));
    expect(c.document.toDelta().operations.first.attributes?['italic'], isTrue);
    expect(c.document.toDelta().operations.last.attributes?['header'], isNull);
  });

  test('选择相同标题不覆盖重做，跨行引用保留原始行归属', () async {
    final s = RichEditorSession(
      initialMarkdown: '## 标题\n\n正文',
      onMarkdownChanged: (_) {},
    );
    addTearDown(s.dispose);
    final c = s.controller;
    final before = c.document.toDelta();
    c.updateSelection(
      TextSelection(baseOffset: c.document.length - 1, extentOffset: 0),
      ChangeSource.local,
    );
    WenyouEditorFormatPolicy.toggle(c, Attribute.blockQuote);
    final after = c.document.toDelta();
    expect(c.document.history.stack.undo, hasLength(1));
    expect(c.getSelectionStyle().attributes['blockquote']?.value, isTrue);
    c.undo();
    expect(c.document.toDelta(), before);
    c.updateSelection(
      const TextSelection.collapsed(offset: 1),
      ChangeSource.local,
    );
    WenyouEditorFormatPolicy.applyHeading(c, 2);
    expect(c.hasUndo, isFalse);
    expect(c.hasRedo, isTrue);
    c.redo();
    expect(c.document.toDelta(), after);
    expect(await s.flush(), isTrue, reason: s.codecFailure);
  });

  test('只读会话不修改正文、待输入样式和历史', () async {
    final s = RichEditorSession(
      initialMarkdown: '甲乙',
      onMarkdownChanged: (_) {},
    );
    addTearDown(s.dispose);
    final c = s.controller;
    final original = c.document.toDelta();
    s.readOnly = true;
    for (final selection in const [
      TextSelection(baseOffset: 2, extentOffset: 0),
      TextSelection.collapsed(offset: 1),
    ]) {
      c.updateSelection(selection, ChangeSource.local);
      final typing = c.toggledStyle;
      for (final command in commands.entries) {
        if (command.key == '剪切') {
          expect(await s.copySelection(cut: true), isFalse);
        } else {
          await command.value(s);
        }
        expect(c.document.toDelta(), original, reason: command.key);
        expect(c.selection, selection);
        expect(c.toggledStyle, typing);
        expect(c.hasUndo, isFalse);
      }
    }
  });
}
