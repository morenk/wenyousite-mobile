import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/editor_toolbar_layout.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_line_metadata.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_format_policy.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar_buttons.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';

const _image = '![图片](https://example.com/i.png)';
const _rule = '甲\n\n---\n\n乙';
const _cases = [
  (
    source: _rule,
    plain: '甲\n\n\uFFFC\n\n乙\n',
    quote: '> 甲\n\n---\n\n> 乙',
    h2: '## 甲\n\n---\n\n## 乙',
  ),
  (
    source: '甲\n\n<br />\n\n---\n\n乙',
    plain: '甲\n\n\n\uFFFC\n\n乙\n',
    quote: '> 甲\n> <br />\n\n---\n\n> 乙',
    h2: '## 甲\n##\n\n---\n\n## 乙',
  ),
  (
    source: '甲\n\n---\n\n<br />\n\n乙',
    plain: '甲\n\n\uFFFC\n\n\n乙\n',
    quote: '> 甲\n\n---\n\n> <br />\n> 乙',
    h2: '## 甲\n\n---\n\n##\n## 乙',
  ),
  (
    source: '甲\n\n$_image\n\n乙',
    plain: '甲\n\n\uFFFC\n\n乙\n',
    quote: '> 甲\n\n> $_image\n\n> 乙',
    h2: '## 甲\n\n## $_image\n\n## 乙',
  ),
  (
    source: '甲\n\n<br />\n\n乙',
    plain: '甲\n\n乙\n',
    quote: '> 甲\n> <br />\n> 乙',
    h2: '## 甲\n##\n## 乙',
  ),
  (
    source: '甲\n\n正文\n\n乙',
    plain: '甲\n正文\n乙\n',
    quote: '> 甲\n> 正文\n> 乙',
    h2: '## 甲\n## 正文\n## 乙',
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadDeterministicTestFonts);
  testWidgets('工具栏和正文样式面板按分隔线两侧的可编辑行高亮、取消及撤销', (tester) async {
    final s = _open(_rule);
    final c = s.controller;
    const full = TextSelection(baseOffset: 7, extentOffset: 0);
    c.updateSelection(full, ChangeSource.local);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: WenyouEditorToolbar(
            controller: c,
            enabled: true,
            layout: EditorToolbarLayout.custom(
              primary: [EditorTool.heading, EditorTool.quote],
              expanded: [],
            ),
            onInsertImage: () async {},
            onSaveDraft: () async {},
          ),
        ),
      ),
    );
    final quote = find.byKey(const Key('editor-quote'));
    final heading = find.byKey(const Key('editor-heading'));
    WenyouEditorToolbarButton button(Finder finder) =>
        tester.widget<WenyouEditorToolbarButton>(finder);
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(quote);
    expect(button(quote).selected, isTrue);
    expect(c.selection, full);
    await tap(quote);
    expect(button(quote).selected, isFalse);
    expect(await s.flush(), isTrue);
    expect(s.localMarkdown, _rule);
    await tap(heading);
    await tap(find.text('H3'));
    expect(button(heading).selected, isTrue);
    expect(c.selection, full);
    await tap(heading);
    final segments = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(segments.selected, {3});
    await tap(find.text('正文'));
    expect(button(heading).selected, isFalse);
    expect(await s.flush(), isTrue);
    expect(s.localMarkdown, _rule);
    c.undo();
    await tester.pumpAndSettle();
    expect(button(heading).selected, isTrue);
    expect(c.selection, full);
    c.updateSelection(
      const TextSelection(baseOffset: 2, extentOffset: 0),
      ChangeSource.local,
    );
    await tester.pump();
    await tap(heading);
    await tap(find.text('正文'));
    c.updateSelection(full, ChangeSource.local);
    await tester.pump();
    expect(button(heading).selected, isFalse);
    await tap(heading);
    expect(
      tester
          .widget<SegmentedButton<int>>(find.byType(SegmentedButton<int>))
          .selected,
      isEmpty,
    );
    await tap(find.text('正文'));
    expect(await s.flush(), isTrue);
    expect(s.localMarkdown, _rule, reason: '混排也能直接切回正文');
    c.updateSelection(
      const TextSelection(baseOffset: 2, extentOffset: 6),
      ChangeSource.local,
    );
    await tester.pump();
    for (final finder in [heading, quote]) {
      expect(button(finder).enabled, isFalse);
      expect(button(finder).selected, isFalse);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final mark in const <Attribute>[
    Attribute.h2,
    Attribute.h3,
    Attribute.blockQuote,
  ]) {
    for (final reverse in [false, true]) {
      test('选区停在乙行首只转换甲 ${mark.key} ${mark.value} 反选 $reverse', () async {
        final s = _open('甲\n乙\n丙');
        final c = s.controller;
        final selected = TextSelection(
          baseOffset: reverse ? 2 : 0,
          extentOffset: reverse ? 0 : 2,
        );
        c.updateSelection(selected, ChangeSource.local);
        final before = c.document.toDelta();
        _apply(c, mark);
        expect(await s.flush(), isTrue, reason: s.codecFailure);
        expect(
          s.localMarkdown,
          mark == Attribute.blockQuote
              ? '> 甲\n\n乙\n丙'
              : '${mark.value == 2 ? '##' : '###'} 甲\n乙\n丙',
        );
        expect(c.selection, selected);
        expect(_active(c, mark), isTrue);
        expect(c.document.collectStyle(2, 1).attributes[mark.key], isNull);
        final reopened = _open(s.localMarkdown).controller;
        expect(reopened.document.toPlainText(), '甲\n乙\n丙\n');
        expect(
          reopened.document.collectStyle(0, 1).attributes[mark.key]?.value,
          mark.value,
        );
        expect(
          reopened.document.collectStyle(2, 1).attributes[mark.key],
          isNull,
        );
        c.undo();
        expect(c.document.toDelta(), before);
        expect(c.selection, selected);
        c.redo();
        expect(c.selection, selected);
        _clear(c, mark);
        expect(c.document.toDelta(), before);
      });
    }
    test('光标和部分反选均能命中末行 ${mark.key} ${mark.value}', () async {
      for (final selected in const [
        TextSelection.collapsed(offset: 2),
        TextSelection(baseOffset: 3, extentOffset: 2),
      ]) {
        final s = _open('甲\n乙');
        final c = s.controller;
        c.updateSelection(selected, ChangeSource.local);
        _apply(c, mark);
        expect(c.document.collectStyle(0, 1).attributes[mark.key], isNull);
        expect(
          c.document.collectStyle(2, 1).attributes[mark.key]?.value,
          mark.value,
        );
        expect(_active(c, mark), isTrue);
        expect(await s.flush(), isTrue, reason: s.codecFailure);
      }
    });
    test('只选结构分隔不改正文或历史，光标在空白处仍能输入 ${mark.key} ${mark.value}', () async {
      final s = _open(_rule);
      final c = s.controller;
      final before = c.document.toDelta();
      c.updateSelection(
        const TextSelection(baseOffset: 6, extentOffset: 2),
        ChangeSource.local,
      );
      _apply(c, mark);
      expect(c.document.toDelta(), before);
      expect(c.hasUndo, isFalse);
      c.updateSelection(
        const TextSelection.collapsed(offset: 2),
        ChangeSource.local,
      );
      _apply(c, mark);
      expect(_active(c, mark), isTrue);
      c.replaceText(2, 0, '新', const TextSelection.collapsed(offset: 3));
      expect(
        c.document.collectStyle(2, 1).attributes[mark.key]?.value,
        mark.value,
      );
      expect(await s.flush(), isTrue, reason: s.codecFailure);
      expect(s.localMarkdown, contains('新'));
    });
  }

  for (final mark in const <Attribute>[Attribute.h2, Attribute.blockQuote]) {
    for (final (index, example) in _cases.indexed) {
      test('混选场景 $index 只转换有效行，保存重开、取消及恢复反选 ${mark.key}', () async {
        final s = _open(example.source);
        final c = s.controller;
        expect(c.document.toPlainText(), example.plain);
        final selected = TextSelection(
          baseOffset: example.plain.length - 1,
          extentOffset: 0,
        );
        c.updateSelection(selected, ChangeSource.local);
        final before = c.document.toDelta();
        _apply(c, mark);
        expect(await s.flush(), isTrue, reason: s.codecFailure);
        expect(
          s.localMarkdown,
          mark == Attribute.h2 ? example.h2 : example.quote,
        );
        expect(_active(c, mark), isTrue);
        expect(c.selection, selected);
        final after = c.document.toDelta();
        for (final op in after.operations) {
          if (op.attributes?[MarkdownDeltaLineMetadata
                  .sourceSeparatorAttribute] ==
              true) {
            expect(op.attributes?[mark.key], isNull);
          }
        }
        expect(c.document.history.stack.undo, hasLength(1));
        c.undo();
        expect(c.document.toDelta(), before);
        expect(c.selection, selected);
        c.redo();
        expect(c.document.toDelta(), after);
        expect(c.selection, selected);
        final reopened = _open(s.localMarkdown);
        expect(reopened.controller.document.toPlainText(), example.plain);
        reopened.controller.updateSelection(selected, ChangeSource.local);
        for (final session in [s, reopened]) {
          final editor = session.controller;
          expect(_active(editor, mark), isTrue);
          _clear(editor, mark);
          expect(_active(editor, mark), isFalse);
          expect(editor.selection, selected);
          expect(await session.flush(), isTrue, reason: session.codecFailure);
          expect(
            _open(session.localMarkdown).controller.document.toPlainText(),
            example.plain,
          );
          editor.undo();
          expect(_active(editor, mark), isTrue);
          expect(editor.selection, selected);
        }
      });
    }
  }
}

RichEditorSession _open(String source) {
  final s = RichEditorSession(
    initialMarkdown: source,
    onMarkdownChanged: (_) {},
  );
  addTearDown(s.dispose);
  return s;
}

void _apply(QuillController c, Attribute mark) {
  if (mark == Attribute.blockQuote) {
    WenyouEditorFormatPolicy.toggle(c, mark);
  } else {
    WenyouEditorFormatPolicy.applyHeading(c, mark.value as int);
  }
}

void _clear(QuillController c, Attribute mark) {
  if (mark == Attribute.blockQuote) {
    WenyouEditorFormatPolicy.toggle(c, mark);
  } else {
    WenyouEditorFormatPolicy.applyHeading(c, 0);
  }
}

bool _active(QuillController c, Attribute mark) => mark == Attribute.blockQuote
    ? EditorFormatSelection(c).hasQuote
    : EditorFormatSelection(c).hasHeading;
