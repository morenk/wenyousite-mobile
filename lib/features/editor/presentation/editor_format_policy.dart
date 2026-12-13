import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_alignment.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_alignment.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/features/editor/presentation/literal_text_quill_controller.dart';

typedef _TextRun = ({int start, int end, Style style});

Iterable<({Line line, int start})> _selectedLines(
  QuillController controller,
) sync* {
  final selection = controller.selection;
  final first = controller.document.queryChild(selection.start);
  var line = first.node as Line?;
  var start = selection.start - first.offset;
  while (line != null && start <= selection.end) {
    yield (line: line, start: start);
    start += line.length;
    line = line.nextLine;
  }
}

/// 行内开关和高亮共用文字叶子。Quill 的换行属于行节点，Embed 不属于文字。
final class EditorFormatSelection {
  EditorFormatSelection(QuillController controller)
    : _style = controller.getSelectionStyle(),
      _runs = controller.selection.isCollapsed
          ? null
          : _textRuns(controller).toList();

  final Style _style;
  final List<_TextRun>? _runs;

  bool get hasHeading => _style.containsKey(Attribute.header.key);
  bool get hasQuote => _style.containsKey(Attribute.blockQuote.key);
  bool get canFormatText => _runs?.isNotEmpty ?? true;

  bool inlineActive(Attribute attribute) {
    final runs = _runs;
    return runs == null
        ? WenyouEditorFormatPolicy.isActive(_style, attribute)
        : runs.isNotEmpty &&
              runs.every(
                (run) =>
                    WenyouEditorFormatPolicy.isActive(run.style, attribute),
              );
  }

  static Iterable<_TextRun> _textRuns(QuillController controller) sync* {
    final selection = controller.selection;
    for (final selected in _selectedLines(controller)) {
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
    _applyBlocks(controller, {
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
    final style = controller.getSelectionStyle();
    final list = attribute.key == Attribute.list.key;
    if (isActive(style, attribute)) {
      _applyBlocks(controller, {
        attribute.key: null,
        if (list) Attribute.indent.key: null,
      });
      return;
    }
    final indent = style.attributes[Attribute.indent.key]?.value;
    _applyBlocks(controller, {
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
    Map<String, Object?> updates,
  ) {
    final patch = Delta();
    var offset = 0;
    for (final (:line, :start) in _selectedLines(controller)) {
      final parent = line.parent;
      final style = parent is Block
          ? parent.style.mergeAll(line.style)
          : line.style;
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
