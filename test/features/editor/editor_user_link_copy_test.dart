import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_link_identity.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_clipboard.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import 'rich_editor_session_test_support.dart';

const _href = '/users/user-peer?rpIdentityId=c00000000000000000000000b';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (title, visible, href) in [
    ('**@同名**', '@同名', _href),
    (r'\@同名', '@同名', _href),
    ('普通昵称', '普通昵称', _href),
    ('**甲**乙', '甲乙', _href),
    ('外链', '外链', 'https://example.org'),
  ]) {
    test('复制链接再粘到旁边时保留独立边界 $title', () async {
      final link = '[$title]($href)';
      String? clipboard;
      final s = RichEditorSession(
        initialMarkdown: '前$link后',
        onMarkdownChanged: (_) {},
        clipboardStore: WenyouEditorClipboardStore(),
        readClipboardText: () async => clipboard,
        writeClipboardText: (text) async => clipboard = text,
      );
      addTearDown(s.dispose);
      final c = s.controller;
      expect(c.document.toPlainText(), '前$visible后\n');
      c.updateSelection(
        TextSelection(baseOffset: 1 + visible.length, extentOffset: 1),
        ChangeSource.local,
      );
      expect(await s.copySelection(), isTrue);
      expect(clipboard, visible);
      c.updateSelection(
        TextSelection.collapsed(offset: 1 + visible.length),
        ChangeSource.local,
      );
      for (final count in [2, 3]) {
        expect(await pasteEditorClipboard(c), isTrue);
        expect(await s.flush(), isTrue);
        expect(c.document.toPlainText(), '前${visible * count}后\n');
        expect(']($href)'.allMatches(s.localMarkdown), hasLength(count));
        expect(s.localMarkdown, isNot(contains('[@同名]')));
      }
    });
  }
  for (final (start, end) in [(3, 3), (2, 4)]) {
    test('编辑相邻同址的不同链接时不猜测新文字的归属 $start', () async {
      final s = RichEditorSession(
        initialMarkdown: '前[甲乙]($_href)[丙丁]($_href)后',
        onMarkdownChanged: (_) {},
      );
      addTearDown(s.dispose);
      final c = s.controller;
      c.updateSelection(
        TextSelection(baseOffset: start, extentOffset: end),
        ChangeSource.local,
      );
      c.replaceText(
        start,
        end - start,
        '新',
        TextSelection.collapsed(offset: start + 1),
      );
      expect(await s.flush(), isTrue);
      final source = s.localMarkdown;
      expect(']($_href)'.allMatches(source), hasLength(2));
      expect(c.document.collectStyle(start, 1).attributes['link'], isNull);
      expect(
        c.document.toPlainText(),
        '前甲乙丙丁后\n'.replaceRange(start, end, '新'),
      );
    });
  }
  test('复制带外层粗体的角色提及保留结构和样式，系统只带当前昵称', () async {
    const node = '**[@同名]($_href)**';
    String? clipboard;
    final s = RichEditorSession(
      initialMarkdown: '前 $node 后',
      mentionLabels: const {'$_href\u0000同名': '新名'},
      onMarkdownChanged: (_) {},
      clipboardStore: WenyouEditorClipboardStore(),
      readClipboardText: () async => clipboard,
      writeClipboardText: (value) async => clipboard = value,
    );
    addTearDown(s.dispose);
    final c = s.controller;
    c.updateSelection(
      const TextSelection(baseOffset: 2, extentOffset: 3),
      ChangeSource.local,
    );
    expect(await s.copySelection(), isTrue);
    expect(clipboard, '@新名');
    c.updateSelection(
      const TextSelection.collapsed(offset: 4),
      ChangeSource.local,
    );
    expect(await pasteEditorClipboard(c), isTrue);
    expect(await s.flush(), isTrue);
    expect(c.document.toPlainText(), '前 \uFFFC \uFFFC后\n');
    expect(node.allMatches(s.localMarkdown), hasLength(2));
    final extensions = MarkdownDeltaCodec.extractExtensionNodes(
      c.document.toDelta(),
    );
    expect(extensions, hasLength(2));
    expect(
      extensions,
      everyElement({
        'type': 'mention',
        'userId': 'user-peer',
        'label': '@同名',
        'sourceHref': _href,
        'targetIdentityId': 'c00000000000000000000000b',
        'mode': 'RP',
      }),
    );
  });
  test('不能从外部的 Delta JSON 或另一个地址借用用户链接来源', () {
    final d = MarkdownDeltaCodec.decode('[甲]($_href)').delta;
    final first = d.operations.first;
    expect(first.attributes?['link'], _href);
    final clone = Delta.fromJson(jsonDecode(jsonEncode(d.toJson())) as List);
    expect(
      () => MarkdownDeltaCodec.encode(clone),
      throwsA(isA<MarkdownCodecException>()),
    );
    final other = Delta()
      ..insert('甲', {
        'link': '/users/other',
        markdownLinkIdentityKey: first.attributes![markdownLinkIdentityKey],
      })
      ..insert('\n');
    expect(
      () => MarkdownDeltaCodec.encode(other),
      throwsA(isA<MarkdownCodecException>()),
    );
  });
}
