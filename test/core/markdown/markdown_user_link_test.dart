import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:wenyousite_mobile/core/markdown/markdown_clipboard_text.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_link_identity.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_mention_target.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_format_policy.dart';
import 'package:wenyousite_mobile/features/editor/presentation/reader_markdown_clipboard_decoder.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/inline_combination_assertions.dart';

const _user = '/users/user-peer';
const _rp = '$_user?rpIdentityId=c00000000000000000000000b';
const _account = '$_user?identityMode=ACCOUNT';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final label in [r'\@同名', '**@同名**', '普通昵称']) {
    for (final action in ['甲', '乙', '新增']) {
      test('旧链接只给相邻的$action 加粗保留地址、显示和样式 $label', () async {
        final source = '甲[$label]($_rp)乙';
        final visible = label == '普通昵称' ? label : '@同名';
        final s = _open(source);
        final c = s.controller;
        if (action == '新增') {
          c.replaceText(0, 0, '首', const TextSelection.collapsed(offset: 1));
        }
        final end = action == '乙' ? c.document.length - 1 : 1;
        c.updateSelection(
          TextSelection(baseOffset: end, extentOffset: end - 1),
          ChangeSource.local,
        );
        WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
        expect(await s.flush(), isTrue);
        final saved = s.localMarkdown;
        final prefix = action == '新增' ? '首' : '';
        expect(saved, contains(']($_rp)'));
        expect(
          RegExp(MarkdownMentionTarget.nodePattern).hasMatch(saved),
          isFalse,
        );
        final expected = '$prefix甲$visible乙';
        expect(MarkdownContent.toPlainTextPreview(saved), expected);
        expect(MarkdownClipboardText.project(saved), expected);
        final before = action == '新增'
            ? '**首**甲'
            : action == '甲'
            ? '**甲**'
            : '甲';
        final after = action == '乙' ? '**乙**' : '乙';
        expect(_reading(saved), _reading('$before[$label]($_rp)$after'));
        final reopened = _open(saved).controller.document;
        expect(reopened.toPlainText(), '$expected\n');
        expect(reopened.root.children, hasLength(1));
        expect(
          reopened.collectStyle(end - 1, 1).attributes['bold']?.value,
          true,
        );
        expect(
          reopened
              .collectStyle(prefix.length + 1, visible.length)
              .attributes['link']
              ?.value,
          _rp,
        );
      });
    }
  }
  for (final href in [_rp, _account, _user]) {
    final actual = '[@同名]($href)';
    final names = {
      MarkdownMentionTarget.parse(href)!.projectionKey('同名'): '当前名',
    };
    for (final label in [
      r'\@同名',
      '**@同名**',
      '~~@同名~~',
      '&#64;同名',
      '`@同名`',
      '普通昵称',
    ]) {
      final ordinary = '[$label]($href)';
      final text = label == '普通昵称' ? label : '@同名';
      final source = '$ordinary$actual$ordinary';
      final projected = '$text@当前名$text';
      test('同址普通链接和提及的独立复制及重开 $href $label', () {
        expect(
          MarkdownContent.toPlainTextPreview(source, mentionLabels: names),
          projected,
        );
        for (final d in [
          MarkdownDeltaCodec.decode(source).delta,
          MarkdownDeltaCodec.decodeReaderClipboard(source).delta,
          decodeReaderMarkdownClipboard(source),
        ]) {
          expect(
            MarkdownClipboardText.projectDelta(d, mentionLabels: names),
            projected,
          );
          expect(d.operations.where((op) => op.data is Map), hasLength(1));
          final saved = MarkdownDeltaCodec.encode(d);
          expect(actual.allMatches(saved), hasLength(1));
          expect(']($href)'.allMatches(saved), hasLength(3));
          expect(_reading(saved), _reading(source));
          expect(
            MarkdownClipboardText.project(saved, mentionLabels: names),
            projected,
          );
        }
      });
      test('同址链接夹着真实提及时加粗首字、撤销及重做 $href $label', () async {
        final s = _open('甲$source乙', names: names);
        final c = s.controller;
        final expected = '甲$text\uFFFC$text乙\n';
        expect(c.document.toPlainText(), expected);
        c.updateSelection(
          const TextSelection(baseOffset: 1, extentOffset: 0),
          ChangeSource.local,
        );
        WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
        expect(await s.flush(), isTrue);
        final saved = s.localMarkdown;
        expect(actual.allMatches(saved), hasLength(1));
        expect(']($href)'.allMatches(saved), hasLength(3));
        expect(_reading(saved), _reading('**甲**$source乙'));
        expect(
          MarkdownClipboardText.project(saved, mentionLabels: names),
          '甲$projected乙',
        );
        final reopened = _open(saved, names: names).controller.document;
        expect(reopened.toPlainText(), expected);
        expect(reopened.collectStyle(0, 1).attributes['bold']?.value, true);
        expect(
          MarkdownDeltaCodec.extractExtensionNodes(reopened.toDelta()),
          hasLength(1),
        );
        c.undo();
        expect(await s.flush(), isTrue);
        expect(
          MarkdownContent.toPlainTextPreview(
            s.localMarkdown,
            mentionLabels: names,
          ),
          '甲$projected乙',
        );
        c.redo();
        expect(await s.flush(), isTrue);
        expect(s.localMarkdown, saved);
      });
    }
  }
  test('去掉标签内加粗并改名，不把普通链接升级为提及', () async {
    final s = _open('甲[**@同名**]($_rp)乙');
    final c = s.controller;
    expect(c.document.toPlainText(), '甲@同名乙\n');
    c.updateSelection(
      const TextSelection(baseOffset: 4, extentOffset: 1),
      ChangeSource.local,
    );
    WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
    expect(await s.flush(), isTrue);
    expect(s.localMarkdown, '甲[\\@同名]($_rp)乙');
    c.replaceText(2, 1, '新', const TextSelection.collapsed(offset: 3));
    expect(await s.flush(), isTrue);
    expect(s.localMarkdown, '甲[\\@新名]($_rp)乙');
    expect(_open(s.localMarkdown).controller.document.toPlainText(), '甲@新名乙\n');
  });
  test('局部改动不拆分同一标签，也不合并相邻同址标签', () async {
    final s = _open('甲[\\@同名]($_rp)[\\@同名]($_rp)乙');
    final c = s.controller;
    expect(c.document.toPlainText(), '甲@同名@同名乙\n');
    c.updateSelection(
      const TextSelection(baseOffset: 3, extentOffset: 2),
      ChangeSource.local,
    );
    WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
    expect(await s.flush(), isTrue);
    final md = s.localMarkdown;
    expect(']($_rp)'.allMatches(md), hasLength(2));
    expect(_reading(md), _reading('甲[\\@**同**名]($_rp)[\\@同名]($_rp)乙'));
    expect(_open(md).controller.document.toPlainText(), '甲@同名@同名乙\n');
  });
  for (final label in [' 昵称', '昵称 ', ' 昵称 ', '*&nbsp;@同名*']) {
    test('原用户链接标签的边缘空格不显示地址 $label', () async {
      final source = '甲[$label]($_rp)乙';
      final visible = label.contains('nbsp') ? '\u00a0@同名' : label;
      final s = _open(source);
      final c = s.controller;
      expect(c.document.toPlainText(), '甲$visible乙\n');
      expect(
        c.document.collectStyle(1, visible.length).attributes['link']?.value,
        _rp,
      );
      c.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 1),
        ChangeSource.local,
      );
      WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
      expect(await s.flush(), isTrue);
      final saved = s.localMarkdown;
      expect(_reading(saved), _reading('**甲**[$label]($_rp)乙'));
      expect(MarkdownClipboardText.project(saved), '甲$visible乙');
      final copied = decodeReaderMarkdownClipboard(saved);
      expect(_reading(MarkdownDeltaCodec.encode(copied)), _reading(saved));
    });
  }
  test('非提及的群体称呼恢复样式后仍是普通文字', () async {
    final s = _open('甲[&#64;全体玩家]($_rp)乙');
    final c = s.controller;
    c.updateSelection(
      const TextSelection(baseOffset: 1, extentOffset: 6),
      ChangeSource.local,
    );
    WenyouEditorFormatPolicy.toggle(c, Attribute.bold);
    expect(await s.flush(), isTrue);
    final saved = s.localMarkdown;
    expect(_reading(saved), _reading('甲[**\\@全体玩家**]($_rp)乙'));
    expect(_open(saved).controller.document.toPlainText(), '甲@全体玩家乙\n');
  });
  test('行内代码、转义括号不参与提及和链接转换', () {
    for (final source in ['`[@同名]($_rp)`', '\\[@同名]($_rp)']) {
      final d = MarkdownDeltaCodec.decode(source).delta;
      expect(MarkdownClipboardText.projectDelta(d), '[@同名]($_rp)');
      expect(
        d.operations.every(
          (op) => op.data is String && op.attributes?['link'] == null,
        ),
        isTrue,
      );
    }
  });
  test('未知参数、标题和不支持的相对地址保持源码兼容', () {
    for (final url in [
      '$_rp&x=1',
      '$_rp "title"',
      '/users/',
      '/admin',
      '//example.org',
    ]) {
      final source = '[普通]($url)';
      final d = MarkdownDeltaCodec.decode(source).delta;
      expect(
        d.operations.every(
          (op) => op.data is String && op.attributes?['link'] == null,
        ),
        isTrue,
      );
      expect(MarkdownDeltaCodec.encode(d), source);
    }
  });
  test('新输入和外部 Delta 不能以普通 link 身份引入相对用户地址', () {
    for (final href in [_user, _rp, _account, '/admin', '$_rp&x=1']) {
      expect(MarkdownContent.isSafeLink(Uri.parse(href)), isFalse);
      for (final id in [null, newMarkdownLinkIdentity()]) {
        final d = Delta()
          ..insert('@同名', {'link': href, markdownLinkIdentityKey: ?id})
          ..insert('\n');
        expect(
          () => MarkdownDeltaCodec.encode(d),
          throwsA(isA<MarkdownCodecException>()),
        );
      }
    }
  });
}

RichEditorSession _open(String source, {Map<String, String> names = const {}}) {
  final session = RichEditorSession(
    initialMarkdown: source,
    mentionLabels: names,
    onMarkdownChanged: (_) {},
  );
  addTearDown(session.dispose);
  return session;
}

List<Object> _reading(String source) => inlineReadingUnits(
  md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    encodeHtml: false,
  ).parseLines(source.split('\n')),
);
