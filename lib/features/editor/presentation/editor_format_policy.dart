import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_alignment.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_alignment.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_line_metadata.dart';
import 'package:wenyousite_mobile/features/editor/presentation/literal_text_quill_controller.dart';

typedef _TextRun = ({int start, int end, Style style});
typedef _FormatLine = ({Line line, int start, Style style});

Iterable<_FormatLine> _selectedLines(QuillController controller) sync* {
  final selection = controller.selection;
  // 范围右端不属于选区，折叠光标则命中当前位置（包括空行和末行）。
  final last = selection.isCollapsed ? selection.start : selection.end - 1;
  final first = controller.document.queryChild(selection.start);
  var line = first.node as Line?;
  var start = selection.start - first.offset;
  while (line != null && start <= last) {
    final leaf = line.first;
    final divider =
        leaf is Embed &&
        leaf.value.type == MarkdownDeltaCodec.horizontalRuleEmbed;
    // 混选时跳过 Markdown 的结构留白。真正的 <br /> 及用户主动落下的光标仍可排版。
    const separatorKey = MarkdownDeltaLineMetadata.sourceSeparatorAttribute;
    final separator =
        !selection.isCollapsed &&
        line.isEmpty &&
        line.style.attributes[separatorKey]?.value == true;
    if (!divider && !separator) {
      final parent = line.parent;
      final style = parent is Block
          ? parent.style.mergeAll(line.style)
          : line.style;
      yield (line: line, start: start, style: style);
    }
    start += line.length;
    line = line.nextLine;
  }
}

/// 工具栏高亮和操作使用相同的目标行，行内格式再按可编辑的文字叶子取交集。
final class EditorFormatSelection {
  EditorFormatSelection(QuillController controller)
    : _selection = controller.selection,
      _lines = _selectedLines(controller).toList(growable: false),
      _typingStyle = controller.selection.isCollapsed
          ? controller.getSelectionStyle()
          : const Style();

  final TextSelection _selection;
  final List<_FormatLine> _lines;
  final Style _typingStyle;
  late final List<_TextRun>? _runs = _selection.isCollapsed
      ? null
      : _textRuns().toList(growable: false);

  bool get canFormatBlocks => _lines.isNotEmpty;
  // 混排时不预选「正文」，否则分段控件会吞掉用户统一切回正文的点击。
  late final int? headingLevel = switch (_blockValue(
    Attribute.header,
    fallback: 0,
  )) {
    0 => 0,
    2 => 2,
    3 => 3,
    _ => null,
  };
  bool get hasHeading => headingLevel != null && headingLevel != 0;
  bool get hasQuote => _blockValue(Attribute.blockQuote) == true;
  bool get canFormatText => _runs?.isNotEmpty ?? true;

  Object? _blockValue(Attribute attribute, {Object? fallback}) {
    if (_lines.isEmpty) return null;
    Object? value(_FormatLine item) =>
        item.style.attributes[attribute.key]?.value ?? fallback;
    final first = value(_lines.first);
    return _lines.every((item) => value(item) == first) ? first : null;
  }

  bool inlineActive(Attribute attribute) {
    final runs = _runs;
    return runs == null
        ? WenyouEditorFormatPolicy.isActive(_typingStyle, attribute)
        : runs.isNotEmpty &&
              runs.every(
                (run) =>
                    WenyouEditorFormatPolicy.isActive(run.style, attribute),
              );
  }

  Iterable<_TextRun> _textRuns() sync* {
    final selection = _selection;
    for (final selected in _lines) {
      var offset = selected.start;
      for (final leaf in selected.line.children) {
        if (offset >= selection.end) return;
        final end = offset + leaf.length;
        if (leaf is QuillText && end > selection.start) {
          yield (
            start: offset.clamp(selection.start, selection.end),
            end: end.clamp(selection.start, selection.end),
            style: leaf.style,
          );
        }
        offset = end;
      }
    }
  }
}

/// Keeps toolbar-created Delta inside the Markdown editor contract.
abstract final class WenyouEditorFormatPolicy {
  static bool isActive(Style style, Attribute attribute) {
    final current = style.attributes[attribute.key];
    return current != null && current.value == attribute.value;
  }

  static MarkdownAlignmentSelectionState alignmentSelection(
    QuillController controller, {
    bool imageAlignment = false,
  }) {
    final selection = controller.selection;
    return MarkdownDeltaAlignment.selectionState(
      controller.document.toDelta(),
      start: selection.start,
      end: selection.end,
      imageEmbed: MarkdownDeltaCodec.imageEmbed,
      horizontalRuleEmbed: MarkdownDeltaCodec.horizontalRuleEmbed,
      imageAlignment: imageAlignment,
    );
  }

  static void applyAlignment(
    QuillController controller,
    WenyouTextAlignment alignment, {
    bool imageAlignment = false,
  }) {
    if (!_canEdit(controller)) return;
    final selection = controller.selection;
    final patch = MarkdownDeltaAlignment.applySelection(
      controller.document.toDelta(),
      start: selection.start,
      end: selection.end,
      alignment: alignment,
      imageEmbed: MarkdownDeltaCodec.imageEmbed,
      horizontalRuleEmbed: MarkdownDeltaCodec.horizontalRuleEmbed,
      imageAlignment: imageAlignment,
    );
    if (patch.isNotEmpty) {
      controller.runExplicitEdit(
        () => controller.compose(patch, selection, ChangeSource.local),
      );
    }
  }

  static void applyHeading(QuillController controller, int level) {
    if (!_canEdit(controller)) return;
    _applyBlocks(controller, EditorFormatSelection(controller), {
      Attribute.header.key: level == 2 || level == 3 ? level : null,
      Attribute.list.key: null,
      Attribute.blockQuote.key: null,
      Attribute.indent.key: null,
    });
  }

  static bool _canEdit(QuillController controller) =>
      !controller.readOnly &&
      controller.selection.isValid &&
      controller.selection.start < controller.document.length &&
      controller.selection.end <= controller.document.length;

  static void toggle(QuillController controller, Attribute attribute) {
    if (!_canEdit(controller)) return;
    if (attribute.key == Attribute.blockQuote.key ||
        attribute.key == Attribute.list.key) {
      _toggleBlock(controller, attribute);
      return;
    }
    _toggleInline(controller, attribute);
  }

  static void applyLink(
    QuillController controller, {
    required TextSelection selection,
    required String url,
  }) {
    final length = selection.end - selection.start;
    if (length <= 0) return;
    controller.formatText(selection.start, length, LinkAttribute(url));
  }

  static void _toggleInline(QuillController controller, Attribute attribute) {
    final selection = EditorFormatSelection(controller);
    if (!selection.canFormatText) return;
    final remove = selection.inlineActive(attribute);
    final runs = selection._runs;
    if (runs == null) {
      controller.runExplicitEdit(
        () => controller.formatSelection(
          remove ? Attribute.clone(attribute, null) : attribute,
        ),
      );
      return;
    }
    final patch = Delta();
    var offset = 0;
    for (final run in runs) {
      if (!remove && isActive(run.style, attribute)) continue;
      patch
        ..retain(run.start - offset)
        ..retain(run.end - run.start, {
          attribute.key: remove ? null : attribute.value,
        });
      offset = run.end;
    }
    controller.runExplicitEdit(
      () => controller.compose(patch, controller.selection, ChangeSource.local),
    );
  }

  static void _toggleBlock(QuillController controller, Attribute attribute) {
    final selection = EditorFormatSelection(controller);
    final list = attribute.key == Attribute.list.key;
    if (selection._blockValue(attribute) == attribute.value) {
      _applyBlocks(controller, selection, {
        attribute.key: null,
        if (list) Attribute.indent.key: null,
      });
      return;
    }
    final indent = selection._blockValue(Attribute.indent);
    _applyBlocks(controller, selection, {
      Attribute.header.key: null,
      Attribute.list.key: list ? attribute.value : null,
      Attribute.blockQuote.key: list ? null : attribute.value,
      Attribute.align.key: null,
      if (!list)
        Attribute.indent.key: null
      else if (indent is int && indent > 2)
        Attribute.indent.key: 2,
    });
  }

  // Quill 会为清除不存在的属性打开合并窗口。互斥块属性只写一次有效行尾变更。
  static void _applyBlocks(
    QuillController controller,
    EditorFormatSelection selection,
    Map<String, Object?> updates,
  ) {
    final patch = Delta();
    var offset = 0;
    for (final (:line, :start, :style) in selection._lines) {
      final changed = {
        for (final entry in updates.entries)
          if (style.attributes[entry.key]?.value != entry.value)
            entry.key: entry.value,
      };
      if (changed.isEmpty) continue;
      final newline = start + line.length - 1;
      patch
        ..retain(newline - offset)
        ..retain(1, changed);
      offset = newline + 1;
    }
    if (patch.isEmpty) return;
    controller.runExplicitEdit(() {
      // Quill 在行首读取样式时排除了标题。与 formatSelection 一样保留光标的待输入块样式。
      if (controller.selection.isCollapsed) {
        controller.toggledStyle = controller.toggledStyle.mergeAll(
          Style.fromJson(updates),
        );
      }
      controller.compose(patch, controller.selection, ChangeSource.local);
    });
  }
}
