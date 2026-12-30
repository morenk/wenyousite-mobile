import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/editor_test_paste.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('富文本工具栏仅在达到九成上限后提示余量', (tester) async {
    final editor = RichEditorSession(
      initialMarkdown: '',
      onMarkdownChanged: (_) {},
    );
    addTearDown(editor.dispose);
    Future<void> show(int count) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: WenyouEditorToolbar(
            controller: editor.controller,
            enabled: true,
            onInsertImage: () async {},
            onSaveDraft: () async {},
            characterCount: count,
            characterLimit: editor.maximumSerializedLength,
          ),
        ),
      ),
    );
    await show(8999);
    expect(find.textContaining('还可输入'), findsNothing);
    await show(9000);
    expect(find.text('还可输入 1000 字'), findsOneWidget);
    await show(10000);
    expect(find.text('还可输入 0 字'), findsOneWidget);
    await show(8999);
    expect(find.textContaining('还可输入'), findsNothing);
  });

  test('以完整 Markdown 码点校验打开、输入、保存与换稿，选区仍为 UTF-16', () async {
    final saved = <String>[];
    final editor = RichEditorSession(
      initialMarkdown: '😀𠮷',
      maximumSerializedLength: 3,
      onMarkdownChanged: saved.add,
    );
    addTearDown(editor.dispose);
    expect(editor.serializedLength, 2);
    editor.controller.replaceText(
      4,
      0,
      '好',
      const TextSelection.collapsed(offset: 5),
    );
    expect(await editor.flush(), isTrue);
    expect(saved.single, '😀𠮷好');
    expect(editor.controller.selection.extentOffset, 5);
    editor.controller.replaceText(
      5,
      0,
      'a',
      const TextSelection.collapsed(offset: 6),
    );
    expect(await editor.flush(), isFalse);
    expect(editor.isOverLimit, isTrue);
    expect(saved, hasLength(1));
    editor.applyExternalMarkdown('e\u0301😀');
    expect(editor.characterCount, 3);
    expect(editor.isOverLimit, isFalse);
  });

  test('粘贴替换按码点比较，拒绝超限时不改变正文、选区与计数', () async {
    var clipboard = '𠮷😀';
    final editor = RichEditorSession(
      initialMarkdown: '😀甲',
      maximumSerializedLength: 3,
      readClipboardText: () async => clipboard,
      onMarkdownChanged: (_) {},
    );
    addTearDown(editor.dispose);
    editor.controller.updateSelection(
      const TextSelection(baseOffset: 2, extentOffset: 3),
      ChangeSource.local,
    );
    await pasteEditorClipboard(editor.controller);
    expect(editor.localMarkdown, '😀𠮷😀');
    expect(editor.controller.selection.extentOffset, 6);
    clipboard = '乙';
    await pasteEditorClipboard(editor.controller);
    expect(
      editor.operationFailure?.kind,
      RichEditorOperationFailureKind.contentTooLong,
    );
    expect(editor.localMarkdown, '😀𠮷😀');
    expect(editor.controller.selection.extentOffset, 6);
    expect(editor.serializedLength, 3);
  });

  test('格式标记也占用提交长度', () async {
    final editor = RichEditorSession(
      initialMarkdown: '**😀**',
      maximumSerializedLength: 5,
      onMarkdownChanged: (_) {},
    );
    addTearDown(editor.dispose);
    expect(editor.characterCount, 5);
    expect(await editor.flush(), isTrue);
  });
}
