import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

/// 光标和正文在同一次本机快照中写入。旧草稿或不同编辑投影仅恢复正文。
class EditorDraftCaret {
  const EditorDraftCaret({
    required this.owner,
    required this.target,
    required this.destination,
  });

  final String owner;
  final String target;
  final String destination;

  String _revision(RichEditorSession editor) => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            owner,
            target,
            destination,
            editor.localMarkdown,
            editor.controller.document.toPlainText(),
          ]),
        ),
      )
      .toString();

  Map<String, Object?>? capture(RichEditorSession editor) {
    final selection = editor.controller.selection;
    if (editor.isDirty ||
        editor.isSourceProtected ||
        !selection.isValid ||
        editor.localMarkdown.isEmpty) {
      return null;
    }
    return {
      'version': 1,
      'revision': _revision(editor),
      'offset': selection.extentOffset,
    };
  }

  void restore(RichEditorSession editor, Object? value) {
    if (value is! Map ||
        value['version'] != 1 ||
        editor.isSourceProtected ||
        value['revision'] != _revision(editor)) {
      return;
    }
    final offset = value['offset'];
    final document = editor.controller.document;
    if (offset is! int || offset < 0 || offset >= document.length) return;
    final plain = document.toPlainText();
    if (offset >= plain.length) return;
    // 拒绝落在代理对中间的损坏偏移，不能根据码点数重新定位。
    final unit = plain.codeUnitAt(offset);
    if (unit >= 0xdc00 && unit <= 0xdfff) return;
    editor.controller.updateSelection(
      TextSelection.collapsed(offset: offset),
      ChangeSource.local,
    );
  }
}
