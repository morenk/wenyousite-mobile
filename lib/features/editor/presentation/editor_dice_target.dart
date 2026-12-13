import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:uuid/uuid.dart';
import 'package:wenyousite_mobile/core/editor/quill_document_range.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_dice_contract.dart';

/// 骰子面板独占输入焦点。提交时不要把打开面板时的位置套用到另一份正文。
final class EditorDiceTarget {
  EditorDiceTarget.capture(QuillController controller)
    : _document = controller.document,
      _selection = controller.selection,
      _before = controller.document.toDelta();

  final Document _document;
  final TextSelection _selection;
  final Delta _before;
  late final bool _atLimit =
      MarkdownDiceContract.countDeltaNodes(_before) >=
      MarkdownDiceContract.maximumNodesPerPost;

  bool _samePosition(QuillController controller) =>
      identical(_document, controller.document) &&
      _selection == controller.selection &&
      isQuillDocumentRangeValid(
        _document,
        _selection.start,
        _selection.end - _selection.start,
      );

  /// 位置一旦失效，即使光标随后回到相同偏移，也不能再用旧面板写入。
  EditorDiceTarget? afterChange(QuillController controller) {
    if (controller.readOnly || !_samePosition(controller)) return null;
    final current = _document.toDelta();
    if (_before == current) return this;
    // 满额时没有可用的插入位置。删掉一颗后，仅在原光标仍有效时解锁。
    if (_atLimit &&
        _selection.isCollapsed &&
        MarkdownDiceContract.countDeltaNodes(current) <
            MarkdownDiceContract.maximumNodesPerPost) {
      return EditorDiceTarget.capture(controller);
    }
    return null;
  }

  bool canInsert(QuillController controller) =>
      !controller.readOnly &&
      !_atLimit &&
      _samePosition(controller) &&
      _before == _document.toDelta();

  bool insert(QuillController controller, String notation) {
    if (!canInsert(controller)) return false;
    final history = _document.history;
    // 不让 Quill 把确认操作与前后快速输入合并成一条历史。
    history.lastRecorded = 0;
    try {
      controller.replaceText(
        _selection.start,
        _selection.end - _selection.start,
        Embeddable(MarkdownDiceContract.embedType, {
          'version': 1,
          'nodeId': const Uuid().v4(),
          'notation': notation,
        }),
        TextSelection.collapsed(offset: _selection.start + 1),
      );
      return _before != _document.toDelta();
    } finally {
      history.lastRecorded = 0;
    }
  }
}
