import 'package:flutter/foundation.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_codec_types.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_inline_boundary.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_inline_code_source.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_inline_runs.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_inline_source.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_link_identity.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_text_color.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_text_font.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_web_link_syntax.dart';

/// Input provenance controls escaping inside a run, never its style boundary.
final class MarkdownDeltaInlineEncoder {
  MarkdownDeltaInlineEncoder(this.output);

  static const literalTextKey = 'wenyou_literal_text';
  static const keepLinkShapeKey = 'wenyou_audio_link_shape';
  static const markKeys = {
    'bold',
    'italic',
    'strike',
    'code',
    'link',
    'color',
    'font',
  };

  final StringBuffer output;
  final _pieces = <({String text, bool literal})>[];
  final _runs = <MarkdownInlineRun>[];
  final _legacy = StringBuffer();
  bool _hasLiteralInput = false;
  bool _keepLinkShape = false;
  String? _afterDecoratedMention;
  final _joinedStrikes = <int>[];
  Map<String, dynamic> _marks = const {};
  String? _codeSource;
  Object? _linkIdentity;

  static Map<String, dynamic> visibleMarks(Map<String, dynamic>? attributes) =>
      {
        for (final key in markKeys)
          if (attributes?[key] != null && attributes?[key] != false)
            key: attributes![key],
      };

  void add(String text, Map<String, dynamic>? attributes) {
    final identity = attributes?[markdownLinkIdentityKey];
    final marks = visibleMarks(attributes);
    final source = attributes?[MarkdownInlineCodeSource.key] as String?;
    // 来源边界只结束链接 run，不能截断整段的规范化上下文。
    if (!mapEquals(marks, _marks) || identity != _linkIdentity) _finishRun();
    _linkIdentity = identity;
    _hasLiteralInput |= attributes?[literalTextKey] == true;
    _keepLinkShape |= attributes?[keepLinkShapeKey] == true;
    _marks = marks;
    // Quill 插字会拆分来源属性；同样式代码仍必须只输出一对分隔符。
    _codeSource = _pieces.isEmpty || source == _codeSource ? source : null;
    _pieces.add((text: text, literal: attributes?[literalTextKey] == true));
  }

  void flush({
    bool preserveSourceWhitespace = false,
    bool literalSource = false,
    String? beforeDecoratedMention,
  }) {
    final afterDecoratedMention = _afterDecoratedMention;
    _afterDecoratedMention = beforeDecoratedMention;
    _finishRun();
    if (_runs.isEmpty) return;
    void write(String value) {
      if (afterDecoratedMention == '~' &&
          value.startsWith('~~') &&
          _runs.first.marks['strike'] == true) {
        _joinedStrikes.add(output.length);
      }
      output.write(
        afterDecoratedMention != null || beforeDecoratedMention != null
            ? MarkdownInlineBoundary.protectMentionEdges(
                value,
                first: afterDecoratedMention != null,
                last: beforeDecoratedMention != null,
              )
            : value,
      );
      if (beforeDecoratedMention == '~' &&
          value.endsWith('~~') &&
          _runs.last.marks['strike'] == true) {
        _joinedStrikes.add(output.length);
      }
    }

    final normalized = MarkdownInlineRuns.normalizeEdges(_runs);
    final canonical = MarkdownInlineBoundary.canonicalize(_legacy.toString());
    // 整行兼容源码由块编码器一次性转义，不能在这里重复转义。
    final hasMarks = normalized.any((run) => run.marks.isNotEmpty);
    var legacy = canonical;
    if (!literalSource && canonical.contains('<')) {
      legacy = hasMarks
          ? MarkdownInlineSource.escapeHtml(
              canonical,
              preserveTextStyle: normalized.any(
                (run) =>
                    run.marks.containsKey('color') ||
                    run.marks.containsKey('font'),
              ),
            )
          : MarkdownInlineSource.escapeHtml(
                  canonical,
                  preserveTextStyle: !_hasLiteralInput,
                ) !=
                canonical
          ? MarkdownContent.literalizeInlineText(
              normalized.map((run) => run.text).join(),
            )
          : canonical;
    }
    if (normalized.every((run) => run.marks.isEmpty)) {
      // 兼容原文和块级空白由外层编码器及最终语义门禁处理。
      // 无样式源码不能被此处行内回退猜测为用户新输入。
      write(
        _hasLiteralInput && !preserveSourceWhitespace
            ? _protectWhitespace(legacy)
            : legacy,
      );
      _legacy.clear();
      _runs.clear();
      _hasLiteralInput = false;
      _keepLinkShape = false;
      _linkIdentity = null;
      return;
    }
    final singleLink = _singleLink(normalized, includeSingle: _keepLinkShape);
    var encoded =
        singleLink != null && MarkdownInlineRuns.matches(singleLink, normalized)
        ? singleLink
        : !_splitsUserLink(_runs) &&
              !RegExp(r'\*{4,}|_{4,}|~{4,}').hasMatch(legacy) &&
              MarkdownInlineRuns.matches(legacy, normalized)
        ? legacy
        : MarkdownInlineRuns.write(normalized);
    // 与提及原有定界符紧邻时优先换用另一种强调拼写。删除线只有
    // 一种拼写，先保护相邻字符，再合并边界上的两对波浪线。
    bool touches(String marker) =>
        afterDecoratedMention == marker && encoded.startsWith(marker) ||
        beforeDecoratedMention == marker && encoded.endsWith(marker);
    if (touches('~')) encoded = MarkdownInlineRuns.write(normalized);
    for (final markers in [('**', '*'), ('__', '*'), ('__', '_')]) {
      if (!touches('*') &&
          !touches('_') &&
          MarkdownInlineRuns.matches(encoded, normalized)) {
        break;
      }
      encoded = MarkdownInlineRuns.write(
        normalized,
        bold: markers.$1,
        italic: markers.$2,
      );
    }
    if (!MarkdownInlineRuns.matches(encoded, normalized)) {
      throw const MarkdownCodecException('行内格式无法安全保存');
    }
    write(preserveSourceWhitespace ? encoded : _protectWhitespace(encoded));
    _legacy.clear();
    _runs.clear();
    _hasLiteralInput = false;
    _keepLinkShape = false;
    _linkIdentity = null;
  }

  /// 只合并已确认两侧都有删除线的边界，原文与代码中的波浪线不参与。
  String finishLine() {
    final line = output.toString();
    if (_joinedStrikes.isEmpty) return line;
    final joined = StringBuffer();
    var start = 0;
    for (final edge in _joinedStrikes) {
      if (edge >= start + 2 && line.startsWith('~~~~', edge - 2)) {
        joined.write(line.substring(start, edge - 2));
        start = edge + 2;
      }
    }
    _joinedStrikes.clear();
    return (joined..write(line.substring(start))).toString();
  }

  // 逐 run 包裹会把一个局部加粗的昵称写成多条链接。
  static bool _splitsUserLink(List<MarkdownInlineRun> runs) {
    for (var i = 1; i < runs.length; i++) {
      final run = runs[i];
      if (run.linkIdentity == runs[i - 1].linkIdentity &&
          isSourceUserLink(run.marks['link'], run.linkIdentity)) {
        return true;
      }
    }
    return false;
  }

  /// 一个链接的标签包含不同 marks 时保持一个外层链接，避免把音频独立
  /// 段落拆成相邻链接；所有候选仍必须通过原有 Delta 语义校验。
  static String? _singleLink(
    List<MarkdownInlineRun> runs, {
    required bool includeSingle,
  }) {
    if (runs.length < 2 && (!includeSingle || runs.first.marks.length < 2)) {
      return null;
    }
    final link = runs.first.marks['link'];
    final identity = runs.first.linkIdentity;
    if (link is! String ||
        runs.any(
          (run) => run.marks['link'] != link || run.linkIdentity != identity,
        )) {
      return null;
    }
    final labels = [
      for (final run in runs)
        MarkdownInlineRun(
          run.text,
          Map<String, dynamic>.from(run.marks)..remove('link'),
          codeSource: run.codeSource,
        ),
    ];
    final destination = MarkdownWebLinkSyntax.encodeDestination(link);
    return '[${MarkdownInlineRuns.write(labels)}]($destination)';
  }

  // 新输入与格式区间的危险块级空白使用等价实体，不加入可见字符。
  // 原始无属性兼容源码仍由既有块级保护处理。
  static String _protectWhitespace(String source) {
    final leading = source.replaceFirstMapped(
      RegExp(r'^ +'),
      (match) => '&#32;' * match[0]!.length,
    );
    return leading.replaceFirstMapped(
      RegExp(r' {2,}$'),
      (match) => match.start > 0 && leading[match.start - 1] == '`'
          ? ' ${'&#32;' * (match[0]!.length - 1)}'
          : '&#32;' * match[0]!.length,
    );
  }

  void _finishRun() {
    if (_pieces.isEmpty) return;
    _validateLink();
    final value = _pieces.map((piece) => piece.text).join();
    final code = _marks['code'] == true;
    if (code) {
      final source =
          MarkdownInlineCodeSource.preserved(value, _codeSource) ??
          _inlineCode(value);
      _runs.add(
        MarkdownInlineRun(
          value,
          _marks,
          codeSource: source,
          linkIdentity: _linkIdentity,
        ),
      );
      _legacy.write(_wrap(source));
    } else {
      final core = value.trim();
      final leading = value.length - value.trimLeft().length;
      final coreEnd = leading + core.length;
      final escaped = StringBuffer();
      // 字符引用解出的群体称呼在套用样式后也不能触发群体提及。
      final literalGroup =
          isSourceUserLink(_marks['link'], _linkIdentity) &&
          value.contains('@全体玩家');
      var offset = 0;
      for (final piece in _pieces) {
        final start = (leading - offset).clamp(0, piece.text.length);
        final end = (coreEnd - offset).clamp(start, piece.text.length);
        final text = piece.text.substring(start, end);
        escaped.write(
          piece.literal || literalGroup
              ? MarkdownContent.literalizeInlineText(text)
              : text,
        );
        offset += piece.text.length;
      }
      var encoded = escaped.toString();
      if (core.isNotEmpty) {
        encoded = _wrap(encoded);
      }
      _runs.add(MarkdownInlineRun(value, _marks, linkIdentity: _linkIdentity));
      _legacy
        ..write(value.substring(0, leading))
        ..write(encoded)
        ..write(value.substring(coreEnd));
    }
    _pieces.clear();
    _marks = const {};
    _codeSource = null;
  }

  void _validateLink() {
    final font = _marks['font'];
    if (font != null && !MarkdownTextFont.accepts(font)) {
      throw const MarkdownCodecException('文字字体无法安全保存');
    }
    final color = _marks['color'];
    if (color != null &&
        (color is! String || !RegExp(r'^#[0-9A-F]{6}$').hasMatch(color))) {
      throw const MarkdownCodecException('文字颜色无法安全保存');
    }
    final link = _marks['link'];
    if (link != null && !isSourceUserLink(link, _linkIdentity)) {
      final uri = link is String ? Uri.tryParse(link) : null;
      if (uri == null ||
          !uri.hasScheme ||
          !MarkdownContent.isSafeLink(uri) ||
          RegExp(r'[\s)]').hasMatch(link as String)) {
        throw const MarkdownCodecException('这个链接暂时无法安全编辑');
      }
    }
  }

  String _wrap(String encoded) {
    final link = _marks['link'];
    final userLink = isSourceUserLink(link, _linkIdentity);
    if (_marks['strike'] == true) encoded = '~~$encoded~~';
    if (link != null && !userLink) encoded = '[$encoded]($link)';
    if (_marks['italic'] == true) encoded = '*$encoded*';
    if (_marks['bold'] == true) encoded = '**$encoded**';
    if (userLink) {
      // 撤销标签内样式后仍是普通链接，不能让首个 @ 触发提及。
      if (encoded.startsWith('@')) encoded = '\\$encoded';
      encoded = '[$encoded]($link)';
    }
    final opening = MarkdownTextColor.openingFor(_marks);
    if (opening.isNotEmpty) {
      encoded = '$opening$encoded</span>';
    }
    return encoded;
  }

  static String _inlineCode(String value) {
    var longestRun = 0;
    var currentRun = 0;
    for (final unit in value.codeUnits) {
      if (unit == 0x60) {
        currentRun += 1;
        if (currentRun > longestRun) longestRun = currentRun;
      } else {
        currentRun = 0;
      }
    }
    final delimiter = '`' * (longestRun + 1);
    final padding =
        value.startsWith('`') ||
        value.endsWith('`') ||
        (value.startsWith(' ') &&
            value.endsWith(' ') &&
            value.trim().isNotEmpty);
    return '$delimiter${padding ? ' ' : ''}$value${padding ? ' ' : ''}$delimiter';
  }
}
