import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_clipboard_text.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_inline_text_elements.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_format_policy.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

const _href = '/users/user-peer?rpIdentityId=c00000000000000000000000b';
const _mention = '[@同名]($_href)';
const _names = {'$_href\u0000同名': '当前名'};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (start, end) in [
    ('**', '**'),
    ('*', '*'),
    ('_', '_'),
    ('__', '__'),
    ('***', '***'),
    ('~~', '~~'),
    ('~~**', '**~~'),
  ]) {
    final wrapped = '$start$_mention$end';
    test('外层样式 $start 提及保持原始标签，编辑、复制和重开只显示昵称', () async {
      final source = '甲 $wrapped 乙';
      final s = _open(source);
      final c = s.controller;
      expect(_read(source), '甲 @当前名 乙');
      expect(
        MarkdownClipboardText.project(source, mentionLabels: _names),
        '甲 @当前名 乙',
      );
      expect(c.document.toPlainText(), '甲 \uFFFC 乙\n');
      expect(MarkdownDeltaCodec.encode(c.document.toDelta()), source);
      c.updateSelection(
        const TextSelection(baseOffset: 1, extentOffset: 0),
        ChangeSource.local,
      );
      WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
      expect(await s.flush(), isTrue);
      final saved = s.localMarkdown;
      expect(_read(saved), '甲 @当前名 乙');
      expect(saved, contains(wrapped));
      final reopened = _open(saved).controller.document;
      expect(reopened.toPlainText(), '甲 \uFFFC 乙\n');
      expect(reopened.collectStyle(0, 1).attributes['bold']?.value, true);
    });
  }
  for (final offset in [0, 1]) {
    test('贴着有格式的真实提及插入文字时保留阅读样式 $offset', () async {
      const source = '**$_mention**';
      final s = _open(source);
      final c = s.controller;
      final at = offset == 0 ? 0 : c.document.length - 1;
      c.replaceText(at, 0, '续', TextSelection.collapsed(offset: at + 1));
      expect(await s.flush(), isTrue);
      final saved = s.localMarkdown;
      expect(saved, contains(source));
      expect(_read(saved), offset == 0 ? '续@当前名' : '@当前名续');
      expect(
        _open(saved).controller.document.toPlainText(),
        offset == 0 ? '续\uFFFC\n' : '\uFFFC续\n',
      );
    });
  }
  for (final (opening, closing, style) in [
    ('**', '**', Attribute.bold),
    ('**', '**', Attribute.italic),
    ('*', '*', Attribute.bold),
    ('~~', '~~', Attribute.strikeThrough),
    ('~~**', '**~~', Attribute.strikeThrough),
  ]) {
    for (final offset in [0, 1]) {
      test('提及 $opening 紧贴新文字 ${style.key} $offset 可独立保存并重开', () async {
        final s = _open('$opening$_mention$closing');
        final c = s.controller;
        c.replaceText(
          offset,
          0,
          '续',
          TextSelection.collapsed(offset: offset + 1),
        );
        c.updateSelection(
          TextSelection(baseOffset: offset, extentOffset: offset + 1),
          ChangeSource.local,
        );
        WenyouEditorFormatPolicy.toggle(c, style);
        expect(await s.flush(), isTrue);
        final saved = s.localMarkdown;
        expect(saved, contains(_mention));
        expect(_read(saved), offset == 0 ? '续@当前名' : '@当前名续');
        final reopened = _open(saved).controller.document;
        expect(reopened.toPlainText(), offset == 0 ? '续\uFFFC\n' : '\uFFFC续\n');
        expect(
          reopened.collectStyle(offset, 1).attributes[style.key]?.value,
          true,
        );
        expect(MarkdownDeltaCodec.encode(reopened.toDelta()), saved);
      });
    }
  }
  test('规范提及外的字面符号、代码与转义不会被吞掉', () {
    for (final source in [
      '甲**$_mention**乙',
      '\\**$_mention**',
      '`**$_mention**`',
    ]) {
      final visible = _read(source);
      expect(visible, contains('**'));
      expect(
        MarkdownClipboardText.project(source, mentionLabels: _names),
        visible,
      );
    }
  });
  testWidgets('阅读页面只投影外层样式提及，不将普通链接升级为提及', (tester) async {
    const source = '[**@同名**]($_href) **$_mention**';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: WenyouMarkdown(data: source, mentionLabels: _names),
        ),
      ),
    );
    expect(find.byType(WenyouMentionLink), findsOneWidget);
    expect(find.text('@当前名'), findsOneWidget);
    expect(find.textContaining('@同名', findRichText: true), findsOneWidget);
    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(
      MarkdownClipboardText.project(source, mentionLabels: _names),
      '@同名 @当前名',
    );
    expect(_open(source).controller.document.toPlainText(), '@同名 \uFFFC\n');
  });
}

String _read(String source) =>
    MarkdownContent.toPlainTextPreview(source, mentionLabels: _names);
RichEditorSession _open(String source) {
  final s = RichEditorSession(
    initialMarkdown: source,
    mentionLabels: _names,
    onMarkdownChanged: (_) {},
  );
  addTearDown(s.dispose);
  return s;
}
