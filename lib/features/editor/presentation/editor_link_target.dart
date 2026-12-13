import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:wenyousite_mobile/core/editor/quill_document_range.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_link_identity.dart';
import 'package:wenyousite_mobile/core/navigation/internal_reference.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_clipboard_paste.dart';
import 'package:wenyousite_mobile/features/editor/presentation/literal_text_quill_controller.dart';

/// 面板打开期间不改变正文选区。只有明确命中一条完整链接，才扩大编辑范围。
final class EditorLinkTarget {
  EditorLinkTarget._(
    this._document,
    this._signature,
    this._selection,
    this._range,
    this.text,
    this.url,
    this.blocked,
  );

  final Document _document;
  final String _signature;
  final TextSelection _selection;
  final TextRange _range;
  final String text;
  final String? url;
  final bool blocked;

  static EditorLinkTarget? capture(QuillController controller) {
    final document = controller.document;
    final selected = controller.selection;
    final raw = readQuillDocumentRange(
      document,
      selected.start,
      selected.end - selected.start,
    );
    if (raw == null) return null;
    final delta = document.toDelta();
    final signature = jsonEncode(delta.toJson());
    EditorLinkTarget blocked() => EditorLinkTarget._(
      document,
      signature,
      selected,
      selected,
      '',
      null,
      true,
    );
    if ((!selected.isCollapsed && raw.trim().isEmpty) ||
        RegExp('[\r\n\uFFFC]').hasMatch(raw) ||
        document
                .collectStyle(selected.start, 0)
                .attributes[Attribute.codeBlock.key]
                ?.value !=
            null) {
      return blocked();
    }

    var offset = 0;
    final operations = delta.operations;
    for (var i = 0; i < operations.length && offset <= selected.end; i++) {
      final op = operations[i];
      final start = offset;
      offset += op.length!;
      final url = op.attributes?[Attribute.link.key];
      var code = op.attributes?[Attribute.inlineCode.key] == true;
      // 同一来源可能跨粗体、颜色等多个片段；相邻同址链接仍是独立对象。
      if (url is String) {
        while (i + 1 < operations.length) {
          final next = operations[i + 1];
          if (next.attributes?[Attribute.link.key] != url ||
              next.attributes?[markdownLinkIdentityKey] !=
                  op.attributes?[markdownLinkIdentityKey]) {
            break;
          }
          code |= next.attributes?[Attribute.inlineCode.key] == true;
          offset += next.length!;
          i++;
        }
      }
      if (selected.end <= start || selected.start >= offset) continue;
      if (code) return blocked();
      if (url is! String) continue;
      // 旧正文里的站内用户链接和传送门也可能是文本标记。只有外链允许改址或移除。
      final uri = Uri.tryParse(url);
      if (uri == null ||
          !MarkdownContent.isSafeLink(uri) ||
          parseInternalReference(url) != null) {
        return blocked();
      }
      if (!selected.isCollapsed &&
          (selected.start != start || selected.end != offset)) {
        return blocked();
      }
      final label = readQuillDocumentRange(document, start, offset - start);
      if (label == null || RegExp('[\r\n\uFFFC]').hasMatch(label)) {
        return blocked();
      }
      return EditorLinkTarget._(
        document,
        signature,
        selected,
        TextRange(start: start, end: offset),
        label,
        url,
        false,
      );
    }
    return EditorLinkTarget._(
      document,
      signature,
      selected,
      selected,
      raw,
      null,
      false,
    );
  }

  /// 传入校验后的地址；仅移除已有链接时省略地址。
  String? apply(
    QuillController controller, {
    String? address,
    String? display,
  }) {
    if (blocked ||
        controller.readOnly ||
        !identical(_document, controller.document) ||
        _selection != controller.selection ||
        _signature != jsonEncode(_document.toDelta().toJson())) {
      return '正文已发生变化，请重新选择文字';
    }
    final entered = display?.trim() ?? '';
    final keepText =
        text.isNotEmpty && (entered.isEmpty || entered == text.trim());
    final label = keepText ? text : (entered.isEmpty ? address ?? '' : entered);
    if (label.trim().isEmpty || RegExp('[\r\n\uFFFC]').hasMatch(label)) {
      return '请选择同一行的普通文字';
    }
    // 选区可能含有分隔空格。原文未改名时把首尾空格留在链接之外，
    // 避免原子传送门规范化标签时吞掉相邻正文的间隔。
    final trimEdges = keepText && url == null;
    final start =
        _range.start + (trimEdges ? text.length - text.trimLeft().length : 0);
    final end =
        _range.end - (trimEdges ? text.length - text.trimRight().length : 0);
    final length = end - start;
    final portal = address == null
        ? null
        : WenyouEditorClipboardPastePlanner.internalReferenceDelta(
            address,
            label,
          );
    final change = Delta();
    if (portal != null) {
      if (label.contains(']')) return '传送门名称不能包含 ]';
      change
        ..retain(start)
        ..insert(portal.operations.single.data)
        ..delete(length);
    } else if (label != text) {
      change
        ..retain(start)
        ..insert(label, {
          Attribute.link.key: address,
          markdownLinkIdentityKey: newMarkdownLinkIdentity(),
          MarkdownDeltaCodec.literalTextAttribute: true,
        })
        ..delete(length);
    } else if (address != url) {
      // 改址和移除不重写文字，保留各自的行内格式和转义来源。
      change
        ..retain(start)
        ..retain(length, {
          Attribute.link.key: address,
          markdownLinkIdentityKey: address == null
              ? null
              : newMarkdownLinkIdentity(),
        });
    }

    void commit() {
      final beforeLength = _document.length;
      if (change.isNotEmpty) {
        controller.compose(change, _selection, ChangeSource.local);
      }
      // 音频投影和站内传送门都是单个原子，按实际文档长度定位。
      controller.updateSelection(
        TextSelection.collapsed(offset: end + _document.length - beforeLength),
        ChangeSource.local,
      );
      // Quill 仅比较 URL，会在相邻同址链接间误续写前一条。
      if (controller
              .getSelectionStyle()
              .attributes[Attribute.link.key]
              ?.value !=
          null) {
        controller.toggledStyle = controller.toggledStyle.put(
          Attribute.clone(Attribute.link, null),
        );
      }
    }

    // 与前后快速输入断开 Quill 的时间合并。
    _document.history.lastRecorded = 0;
    if (controller is LiteralTextQuillController) {
      controller.runEditCommand(commit);
    } else {
      commit();
    }
    _document.history.lastRecorded = 0;
    return null;
  }
}
