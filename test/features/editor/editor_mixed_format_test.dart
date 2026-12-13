import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_audio_embed.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/media/media_audio.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_format_policy.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar_buttons.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';
import 'thread_compose_page_test_support.dart';

const _atoms = {
  '提及': '[@张三](/users/zhang)',
  '骰子': '[[dice:v1:bf48403c-7569-4c37-b56f-e4eaf38ae8df:1d20]]',
  '传送门': '[传送门](/threads/cmsewdo0h000x7qv6aa77ll1v)',
  '表情':
      '![表情](https://cdn.example.com/sticker.webp "wenyousite-sticker:v1:cm1234567890123456789012")',
};
const _marks = [
  Attribute.bold,
  Attribute.italic,
  Attribute.strikeThrough,
  Attribute.inlineCode,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadDeterministicTestFonts);
  for (final atom in _atoms.entries) {
    for (final mark in _marks) {
      test('${atom.key}与文字反选切换 ${mark.key} 保存重开且一步撤销', () async {
        final session = _open('甲${atom.value}乙');
        final c = session.controller;
        const selection = TextSelection(baseOffset: 3, extentOffset: 0);
        c.updateSelection(selection, ChangeSource.local);
        expect(c.document.toPlainText(), '甲\uFFFC乙\n');
        final original = c.document.toDelta();
        final embed = original.operations[1];
        expect(embed.data, isA<Map>());
        WenyouEditorFormatPolicy.toggle(c, mark);
        expect(await session.flush(), isTrue, reason: session.codecFailure);
        final formatted = c.document.toDelta();
        expect(c.selection, selection);
        expect(c.document.history.stack.undo, hasLength(1));
        final reopened = _open(session.localMarkdown).controller;
        for (final editor in [c, reopened]) {
          expect(editor.document.toPlainText(), '甲\uFFFC乙\n');
          final ops = editor.document.toDelta().operations;
          expect(ops, hasLength(4));
          expect(ops[0].attributes?[mark.key], true);
          expect(ops[1], embed);
          expect(ops[2].attributes?[mark.key], true);
          expect(ops[3].attributes?[mark.key], isNull);
        }
        c.undo();
        expect(c.document.toDelta(), original);
        expect(c.selection, selection);
        c.redo();
        expect(c.document.toDelta(), formatted);
        expect(c.selection, selection);
        WenyouEditorFormatPolicy.toggle(c, mark);
        expect(c.document.toDelta(), original);
        expect(await session.flush(), isTrue);
        c.undo();
        expect(c.document.toDelta(), formatted);
      });
    }
  }

  test('反选只包含原子时切换不修改正文及历史', () async {
    final session = _open('甲${_atoms['提及']}乙');
    final c = session.controller;
    const selection = TextSelection(baseOffset: 2, extentOffset: 1);
    c.updateSelection(selection, ChangeSource.local);
    final original = c.document.toDelta();
    for (final mark in _marks) {
      WenyouEditorFormatPolicy.toggle(c, mark);
      expect(c.document.toDelta(), original);
      expect(c.selection, selection);
      expect(c.hasUndo, isFalse);
    }
    expect(await session.flush(), isTrue);
  });

  test('部分文字已加粗时先补齐再全部取消，不丢链接、字体、颜色和斜体', () async {
    final s = _open(
      '前<span data-wenyou-font-v1="wenkai" data-wenyou-color-v1="#D14343">'
      '[**富**](https://example.com/a)</span>${_atoms['提及']}*乙*后',
    );
    final c = s.controller;
    expect(c.document.toPlainText(), '前富\uFFFC乙后\n');
    c.updateSelection(
      const TextSelection(baseOffset: 4, extentOffset: 1),
      ChangeSource.local,
    );
    final before = c.document.toDelta();
    final rich = before.operations[1];
    expect(rich.attributes, containsPair('link', 'https://example.com/a'));
    expect(rich.attributes, containsPair('color', '#D14343'));
    expect(rich.attributes, contains('font'));
    expect(rich.attributes, containsPair('bold', true));
    expect(EditorFormatSelection(c).inlineActive(Attribute.bold), isFalse);
    WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
    expect(EditorFormatSelection(c).inlineActive(Attribute.bold), isTrue);
    expect(
      c.document.toDelta(),
      before.compose(
        Delta()
          ..retain(3)
          ..retain(1, {'bold': true}),
      ),
    );
    expect(await s.flush(), isTrue, reason: s.codecFailure);
    final reopened = _open(s.localMarkdown).controller;
    final attrs = reopened.document.toDelta().operations[1].attributes;
    for (final key in ['link', 'color', 'font', 'bold']) {
      expect(attrs?[key], rich.attributes?[key]);
    }
    WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
    expect(
      c.document.toDelta(),
      before.compose(
        Delta()
          ..retain(1)
          ..retain(1, {'bold': null}),
      ),
    );
    expect(await s.flush(), isTrue);
    c.undo();
    c.undo();
    expect(c.document.toDelta(), before);
  });

  test('跨行选区只标记文字，保留音频、图片和空行', () async {
    const url = 'https://storage.example/audio.mp3';
    final audio = MediaAudio.parse({
      'sourceUrl': url,
      'mediaId': 'audio',
      'contentType': 'audio/mpeg',
      'size': 16000,
      'durationMs': 123000,
    })!;
    RichEditorSession open(String source) {
      final s = RichEditorSession(
        initialMarkdown: source,
        initialMediaAudios: {url: audio},
        onMarkdownChanged: (_) {},
      );
      addTearDown(s.dispose);
      return s;
    }

    final s = open(
      '甲\n\n[雨夜]($url)\n\n![图片](https://example.com/image.png)\n\n乙',
    );
    final c = s.controller;
    final before = c.document.toDelta();
    final plain = c.document.toPlainText();
    // 音频来源是独立的普通链接段，按换行契约与「甲」之间没有额外空行。
    expect(plain, '甲\n\uFFFC\n\n\uFFFC\n\n乙\n');
    final embeds = before.operations.map((op) => op.data).whereType<Map>();
    expect(embeds.first, contains(MarkdownAudioEmbed.type));
    expect(embeds.last, contains(MarkdownDeltaCodec.imageEmbed));
    c.updateSelection(
      const TextSelection(baseOffset: 1, extentOffset: 8),
      ChangeSource.local,
    );
    WenyouEditorFormatPolicy.toggle(c, Attribute.italic);
    expect(c.document.toDelta(), before);
    expect(c.hasUndo, isFalse);
    c.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 9),
      ChangeSource.local,
    );
    WenyouEditorFormatPolicy.toggle(c, Attribute.italic);
    final expected = before.compose(
      Delta()
        ..retain(1, {'italic': true})
        ..retain(7)
        ..retain(1, {'italic': true}),
    );
    expect(c.document.toDelta(), expected);
    expect(await s.flush(), isTrue, reason: s.codecFailure);
    final reopened = open(s.localMarkdown);
    expect(reopened.controller.document.toPlainText(), plain);
    // 链接的会话内编号在重开时重新分配，核对实际音频标签、地址和格式。
    final restored = reopened.controller.document.toDelta().operations;
    expect(restored.first.attributes, containsPair('italic', true));
    expect(
      restored[restored.length - 2].attributes,
      containsPair('italic', true),
    );
    final restoredMedia = restored.where((op) => op.data is Map);
    expect(restoredMedia, hasLength(2));
    expect(restoredMedia.last.data, embeds.last);
    final link = MarkdownAudioEmbed.content(
      (restoredMedia.first.data as Map)[MarkdownAudioEmbed.type],
    )!.operations.single;
    expect(link.data, '雨夜');
    expect(link.attributes, containsPair('link', url));
    expect(link.attributes?['italic'], isNull);
    c.undo();
    expect(c.document.toDelta(), before);
  });

  testWidgets('主题编辑页反选提及和文字，工具栏只按文字高亮，快照可重开', (tester) async {
    final store = ThreadComposePageTestMemorySnapshotStore();
    final repository = ThreadComposePageTestFakeRepository();
    final page =
        await threadComposePageTestReadyController(
            store,
            repository: repository,
          )
          ..updateTitle('混排回归')
          ..updateCategory('TRPG')
          ..updateBody('甲${_atoms['提及']}乙');
    await threadComposePageTestPumpPage(tester, page, withThreadRoute: true);
    QuillController editor() => tester
        .widget<QuillEditor>(find.byKey(const Key('compose-body')))
        .controller;
    final button = find.byKey(const Key('editor-bold'));
    WenyouEditorToolbarButton bold() =>
        tester.widget<WenyouEditorToolbarButton>(button);
    final c = editor();
    c.replaceText(0, 0, '新', const TextSelection.collapsed(offset: 1));
    c.updateSelection(
      const TextSelection(baseOffset: 3, extentOffset: 2),
      ChangeSource.local,
    );
    await tester.pump();
    expect(bold().enabled, isFalse);
    const selected = TextSelection(baseOffset: 4, extentOffset: 1);
    c.updateSelection(selected, ChangeSource.local);
    await tester.pump();
    expect(bold().enabled, isTrue);
    expect(bold().selected, isFalse);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(c.selection, selected);
    expect(bold().selected, isTrue);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(bold().selected, isFalse);
    c.undo();
    await tester.pump(const Duration(seconds: 1));
    expect(bold().selected, isTrue);
    await page.flushLocalSnapshot();
    expect(store.snapshot!.body, contains(_atoms['提及']));
    await tester.pumpWidget(const SizedBox.shrink());
    final reopened = await threadComposePageTestReadyController(
      store,
      repository: repository,
    );
    await threadComposePageTestPumpPage(
      tester,
      reopened,
      withThreadRoute: true,
    );
    final restored = editor();
    expect(restored.document.toPlainText(), '新甲\uFFFC乙\n');
    expect(
      restored.document.toDelta().operations[2].data,
      contains(MarkdownDeltaCodec.mentionEmbed),
    );
    for (final offset in [0, 1, 3]) {
      expect(
        restored.document.collectStyle(offset, 1).attributes['bold']?.value,
        offset == 0 ? null : true,
      );
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

RichEditorSession _open(String markdown) {
  final session = RichEditorSession(
    initialMarkdown: markdown,
    onMarkdownChanged: (_) {},
  );
  addTearDown(session.dispose);
  return session;
}
