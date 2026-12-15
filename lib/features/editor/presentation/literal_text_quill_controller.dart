// ignore_for_file: experimental_member_use
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:wenyousite_mobile/core/editor/quill_document_range.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_line_metadata.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_link_identity.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_paragraph_boundaries.dart';
import 'package:wenyousite_mobile/core/navigation/internal_reference.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_clipboard_paste.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_divider_structure.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_document_alignment.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_link_source.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_selection_history.dart';

/// 只包裹用户明确执行的同步命令。普通输入和 IME 继续沿用 Quill 的时间合并。
extension EditorCommandHistory on QuillController {
  void runExplicitEdit(void Function() edit) {
    if (readOnly) return;
    final history = document.history;
    history.lastRecorded = 0;
    try {
      final controller = this;
      if (controller is LiteralTextQuillController) {
        controller.runEditCommand(edit);
      } else {
        edit();
      }
    } finally {
      history.lastRecorded = 0;
    }
  }
}

typedef EditorTypingStyleSnapshot = ({
  Document document,
  Style style,
  bool hasColor,
  String? color,
  int generation,
  bool hasFont,
  String? font,
  int fontGeneration,
});

/// Marks literal source at the exact offset before async changes can race.
class LiteralTextQuillController extends QuillController {
  LiteralTextQuillController({
    required super.document,
    required super.selection,
    required super.config,
    this.readComposingRange,
  });

  final TextRange Function()? readComposingRange;
  final _selectionHistory = EditorSelectionHistory();
  bool _hasTypingColor = false;
  String? _typingColor;
  int _editDepth = 0;
  bool _textColorInputEnabled = true;
  int _typingInputGeneration = 0;
  bool _hasTypingFont = false;
  String? _typingFont;
  int _fontGeneration = 0;
  String? _fontApplication;
  int _fontApplicationGeneration = 0;
  String? get fontApplication => _fontApplication;
  int get fontApplicationGeneration => _fontApplicationGeneration;

  /// 仅作者明确选用触发进度，草稿恢复/阅读/粘贴不产生选择意图。
  void beginFontApplication(String? font) {
    _fontApplication = font;
    _fontApplicationGeneration++;
    notifyListeners();
  }

  /// 字体仅属于当前光标，输入和 IME 保持，主动移位或历史操作退出。
  void useFontForTyping(String? font) {
    if (readOnly) return;
    _hasTypingFont = true;
    _typingFont = font;
    document.history.lastRecorded = 0;
    _restoreTypingStyle();
    notifyListeners();
  }

  void _clearTypingFont({bool invalidateSnapshot = false}) {
    _hasTypingFont = false;
    _typingFont = null;
    if (invalidateSnapshot) _fontGeneration++;
    toggledStyle = toggledStyle.removeAll({Attribute.font});
  }

  bool get textColorInputEnabled => _textColorInputEnabled;
  set textColorInputEnabled(bool enabled) {
    if (_textColorInputEnabled == enabled) return;
    _textColorInputEnabled = enabled;
    _typingInputGeneration++;
    _hasTypingColor = false;
    _typingColor = null;
    toggledStyle = toggledStyle.removeAll({Attribute.color});
  }

  /// 未选色／显式 RGB／显式默认属于会话输入状态，不写入正文或草稿。
  void useColorForTyping(String? color) {
    if (readOnly || !_textColorInputEnabled) return;
    _hasTypingColor = true;
    _typingColor = color;
    document.history.lastRecorded = 0;
    _restoreTypingStyle();
    notifyListeners();
  }

  void useDefaultColorForTyping() => useColorForTyping(null);

  EditorTypingStyleSnapshot captureTypingStyle() => (
    document: document,
    style: toggledStyle,
    hasColor: _hasTypingColor,
    color: _typingColor,
    generation: _typingInputGeneration,
    hasFont: _hasTypingFont,
    font: _typingFont,
    fontGeneration: _fontGeneration,
  );

  /// 工具面板恢复的是原输入位置，不能被当成主动移位清掉未落地样式。
  /// 快照只对同一文档和仍允许写色的会话有效。
  void restoreToolSelection(
    TextSelection selected, {
    EditorTypingStyleSnapshot? snapshot,
  }) {
    final saved = snapshot ?? captureTypingStyle();
    if (!identical(saved.document, document)) return;
    _withTypingStyleState(() {
      final canRestoreColor =
          saved.generation == _typingInputGeneration &&
          _textColorInputEnabled &&
          !readOnly;
      _hasTypingColor = saved.hasColor && canRestoreColor;
      _typingColor = _hasTypingColor ? saved.color : null;
      final canRestoreFont =
          saved.fontGeneration == _fontGeneration && !readOnly;
      _hasTypingFont = saved.hasFont && canRestoreFont;
      _typingFont = _hasTypingFont ? saved.font : null;
      super.updateSelection(selected, ChangeSource.local);
      toggledStyle = canRestoreColor
          ? saved.style
          : saved.style.removeAll({Attribute.color});
      if (!canRestoreFont) {
        toggledStyle = toggledStyle.removeAll({Attribute.font});
      }
      _restoreTypingStyle();
      notifyListeners();
    });
  }

  @override
  set readOnly(bool value) {
    if (value) {
      _fontApplication = null;
      _clearTypingFont(invalidateSnapshot: true);
      _typingInputGeneration++;
      _hasTypingColor = false;
      _typingColor = null;
      toggledStyle = toggledStyle.removeAll({Attribute.color});
    }
    super.readOnly = value;
  }

  String? get typingColor => !_textColorInputEnabled
      ? null
      : _hasTypingColor
      ? _typingColor
      : super.getSelectionStyle().attributes[Attribute.color.key]?.value
            as String?;

  void _restoreTypingStyle() {
    if (_hasTypingFont) {
      toggledStyle = toggledStyle.put(
        Attribute.clone(Attribute.font, _typingFont),
      );
    }
    if (_hasTypingColor || !_textColorInputEnabled) {
      toggledStyle = toggledStyle.put(
        Attribute.clone(Attribute.color, typingColor),
      );
    }
  }

  // 只把单行文字接到原有外链中。站内引用和带结构的剪贴板保留各自的规则。
  EditorLinkSource? _plainTextLink(Delta source) {
    if (!selection.isValid || source.operations.length != 1) return null;
    final data = source.operations.single.data;
    if (data is! String || data.contains('\n') || data.contains('\r')) {
      return null;
    }
    final link = findEditorLinkSource(
      document.toDelta(),
      selection.start,
      selection.end - selection.start,
    );
    if (link == null) return null;
    final uri = Uri.tryParse(link.url);
    return uri != null &&
            MarkdownContent.isSafeLink(uri) &&
            parseInternalReference(link.url) == null
        ? link
        : null;
  }

  /// 纯文本粘贴在提交时取得输入色、字体和链接，验证与插入使用同一份 Delta。
  /// 结构化片段不调用这里，行内样式只属于非换行的普通字符。
  Delta stylePlainTextPaste(Delta source) {
    final link = _plainTextLink(source);
    final color = typingColor;
    final result = Delta();
    for (final operation in source.operations) {
      final text = operation.data;
      if (text is! String) {
        result.insert(text, operation.attributes);
        continue;
      }
      final parts = text.split('\n');
      for (var index = 0; index < parts.length; index++) {
        if (parts[index].isNotEmpty) {
          final attributes = Map<String, dynamic>.from(
            operation.attributes ?? {},
          )..remove('color');
          if (color != null) attributes['color'] = color;
          if (link != null) {
            attributes[Attribute.link.key] = link.url;
            if (link.identity != null) {
              attributes[markdownLinkIdentityKey] = link.identity;
            }
          }
          if (_hasTypingFont) {
            attributes.remove('font');
            if (_typingFont != null) attributes['font'] = _typingFont;
          }
          result.insert(parts[index], attributes.isEmpty ? null : attributes);
        }
        if (index < parts.length - 1) {
          final attributes =
              Map<String, dynamic>.from(operation.attributes ?? {})
                ..remove('color')
                ..remove('font');
          result.insert('\n', attributes.isEmpty ? null : attributes);
        }
      }
    }
    return result;
  }

  @override
  set document(Document value) {
    _fontApplication = null;
    _clearTypingFont(invalidateSnapshot: true);
    _hasTypingColor = false;
    _typingColor = null;
    toggledStyle = const Style();
    super.document = value;
  }

  @override
  void updateSelection(TextSelection textSelection, ChangeSource source) {
    // 输入、撤销及音频投影的位置补偿不是用户主动移动光标；同选区的
    // 焦点恢复和 IME 回报也不能取消尚未落地的输入色。
    if (_editDepth == 0 &&
        (textSelection.baseOffset != selection.baseOffset ||
            textSelection.extentOffset != selection.extentOffset)) {
      _hasTypingColor = false;
      _typingColor = null;
      _clearTypingFont();
    }
    super.updateSelection(textSelection, source);
    _restoreTypingStyle();
  }

  /// 复合命令的正文变化与最终选区一起附着于同一原生历史条目。
  void runEditCommand(void Function() command) =>
      _withTypingStyleState(() => _selectionHistory.record(this, command));

  /// 只拆分用户直接删除整个选区的操作。组词、连续退格和复合命令内部的
  /// 删除仍归原操作，音频投影也要和触发它的替换留在同一步。
  void runTextReplacement(
    int index,
    int length,
    Object? data,
    void Function() replace,
  ) {
    if (_editDepth == 0 &&
        data == '' &&
        length > 0 &&
        selection.start == index &&
        selection.end == index + length) {
      final composing = readComposingRange?.call() ?? TextRange.empty;
      if (!composing.isValid || composing.isCollapsed) {
        runExplicitEdit(replace);
        return;
      }
    }
    runEditCommand(replace);
  }

  void projectDocumentView(Delta Function(Delta) project) =>
      _withTypingStyleState(() => _selectionHistory.projectView(this, project));

  void _withTypingStyleState(void Function() command) {
    _editDepth++;
    try {
      command();
    } finally {
      _editDepth--;
      _restoreTypingStyle();
    }
  }

  @override
  void undo() {
    _fontApplication = null;
    _clearTypingFont(invalidateSnapshot: true);
    _withTypingStyleState(
      () => _selectionHistory.restore(this, super.undo, undo: true),
    );
  }

  @override
  void redo() {
    _fontApplication = null;
    _clearTypingFont(invalidateSnapshot: true);
    _withTypingStyleState(
      () => _selectionHistory.restore(this, super.redo, undo: false),
    );
  }

  @override
  void formatText(
    int index,
    int len,
    Attribute? attribute, {
    bool shouldNotifyListeners = true,
  }) => runEditCommand(() {
    super.formatText(
      index,
      len,
      attribute,
      shouldNotifyListeners: shouldNotifyListeners,
    );
    preserveEditorDividerBlocks(this);
  });

  @override
  void compose(Delta delta, TextSelection textSelection, ChangeSource source) =>
      runEditCommand(() {
        super.compose(delta, textSelection, source);
        preserveEditorDividerBlocks(this);
      });

  @override
  Style getSelectionStyle() {
    var selected = super.getSelectionStyle();
    if (selection.isCollapsed && _hasTypingFont) {
      selected = selected.put(Attribute.clone(Attribute.font, _typingFont));
    }
    if (selection.isCollapsed && (_hasTypingColor || !_textColorInputEnabled)) {
      selected = selected.put(Attribute.clone(Attribute.color, typingColor));
    }
    if (!selection.isCollapsed) return selected;
    final actual = _actualLineStyle(selection.start);
    if (actual == null) return selected;
    // Quill 空行会沿前文收集样式；行内续写可以继承，块归属必须来自当前行。
    // 工具栏状态、格式切换和回车共用该事实，不再逐种格式修补空状态。
    return Style.attr({
      for (final entry in selected.attributes.entries)
        if (entry.value.scope != AttributeScope.block) entry.key: entry.value,
      for (final entry in actual.attributes.entries)
        if (entry.value.scope == AttributeScope.block) entry.key: entry.value,
    }).mergeAll(
      Style.attr({
        for (final entry in toggledStyle.attributes.entries)
          if (entry.value.scope == AttributeScope.block) entry.key: entry.value,
      }),
    );
  }

  Style? _actualLineStyle(int position) {
    final line = document.queryChild(position).node;
    if (line is! Line) return null;
    final parent = line.parent;
    return parent is Block ? parent.style.mergeAll(line.style) : line.style;
  }

  @override
  void replaceText(
    int index,
    int len,
    Object? data,
    TextSelection? textSelection, {
    bool ignoreFocus = false,
    bool shouldNotifyListeners = true,
  }) {
    final selectedText = readQuillDocumentRange(
      document,
      index,
      len,
      includeTerminalNewline: true,
    );
    if (selectedText == null) return;
    runTextReplacement(index, len, data, () {
      _replaceLiteralText(
        index,
        len,
        data,
        textSelection,
        selectedText: selectedText,
        ignoreFocus: ignoreFocus,
        shouldNotifyListeners: shouldNotifyListeners,
      );
      preserveEditorDividerBlocks(this);
    });
  }

  void _replaceLiteralText(
    int index,
    int len,
    Object? data,
    TextSelection? textSelection, {
    required String selectedText,
    required bool ignoreFocus,
    required bool shouldNotifyListeners,
  }) {
    final before = document.toDelta();
    if (data is String) _restoreTypingStyle();
    // 外来 Delta 已携带完整颜色和字体事实。Quill 的非 String 补样式只作用
    // 第一个字符，不能让光标处的待输入样式污染已校验的粘贴候选。
    if (data is Delta) {
      toggledStyle = toggledStyle.removeAll({Attribute.color, Attribute.font});
    }
    final explicitLink = toggledStyle.attributes[Attribute.link.key];
    final inherited =
        explicitLink == null &&
            data is String &&
            data.isNotEmpty &&
            !data.contains('\n')
        ? _implicitLink(before, index, len)
        : null;
    final preservesLink = explicitLink?.value != null || inherited != null;
    if (data == ' ' && len == 0 && index > 0) {
      final left = document.collectStyle(index - 1, 1).attributes;
      final right = document.collectStyle(index, 1).attributes;
      for (final entry in left.entries) {
        if (entry.value.isInline &&
            entry.value.value != right[entry.key]?.value &&
            !toggledStyle.attributes.containsKey(entry.key)) {
          toggledStyle = toggledStyle.put(Attribute.clone(entry.value, null));
        }
      }
    }
    final inputColor = typingColor;
    final hasInputFont = _hasTypingFont;
    final inputFont = _typingFont;
    final internalReference = data is String
        ? WenyouEditorClipboardPastePlanner.internalReferenceDelta(
            data,
            selectedText,
          )
        : null;
    final newline = _plainNewline(data, index);
    final effectiveData = internalReference ?? newline ?? data;
    final continuationStyle = newline != null && keepStyleOnNewLine
        ? Style.attr(
            Map.fromEntries(
              getSelectionStyle().attributes.entries.where(
                (entry) =>
                    entry.value.isInline && entry.key != Attribute.link.key,
              ),
            ),
          )
        : null;
    final effectiveSelection = internalReference == null
        ? textSelection
        : TextSelection.collapsed(offset: index + 1);
    final multilineStyle =
        effectiveData is String &&
            effectiveData.length > 1 &&
            effectiveData.contains('\n')
        ? Style.attr(
            Map.fromEntries(
              {
                ...getSelectionStyle().attributes,
                // 显式关闭也必须覆盖从当前位置收集的样式。
                ...toggledStyle.attributes,
              }.entries.where((entry) => entry.value.isInline),
            ),
          )
        : const Style();
    // Quill 会把待输入色保留到整个 String（包括换行）。文字颜色由下方
    // 非换行范围统一应用；含 LF 的多字符输入也逐文字段应用其他行内格式，
    // 单个回车继续使用原有块规则。事务结束再恢复临时输入色。
    toggledStyle = toggledStyle.removeAll({
      Attribute.color,
      if (hasInputFont) Attribute.font,
      ...multilineStyle.values,
    });
    if (_containsEmbed(effectiveData)) {
      // Quill applies pending inline toolbar styles to every replacement,
      // including embeds. Protocol nodes must remain attribute-free so the
      // Markdown codec can persist them without weakening its fail-closed
      // validation.
      toggledStyle = const Style();
    }
    super.replaceText(
      index,
      len,
      effectiveData,
      effectiveSelection,
      ignoreFocus: ignoreFocus,
      shouldNotifyListeners: shouldNotifyListeners,
    );
    final insertedLength = switch (effectiveData) {
      String value => value.length,
      Delta value => MarkdownDeltaLineMetadata.documentLength(value),
      Embeddable() => 1,
      _ => 0,
    };
    final sourceSeparatorPatch = MarkdownDeltaLineMetadata.sourceSeparatorPatch(
      before: before,
      after: document.toDelta(),
      index: index,
      replacedLength: len,
      insertedLength: insertedLength,
      insertedDelta: effectiveData is Delta ? effectiveData : null,
    );
    if (sourceSeparatorPatch.isNotEmpty) {
      document.compose(sourceSeparatorPatch, ChangeSource.local);
    }
    if (effectiveData is Delta && effectiveSelection != null) {
      // 调用方已按 Delta 的实际长度给出终点，不应再使用 Quill 将整个
      // 片段当成单个 embed 的位置补偿；后续块边界补丁只转换一次。
      updateSelection(effectiveSelection, ChangeSource.local);
    }
    if (effectiveData is Delta &&
        effectiveData.operations.any(
          (operation) =>
              operation.attributes?[MarkdownDeltaLineMetadata
                  .sourceSeparatorAttribute] ==
              true,
        )) {
      final current = document.toDelta();
      final patch = current.diff(MarkdownParagraphBoundaries.collapse(current));
      if (patch.isNotEmpty) {
        // Delta 替换已包含准确插入长度，使用调用方的插入终点，避免
        // Quill 再把整个片段当成一个 embed 计算位置偏移。
        final intended = effectiveSelection ?? selection;
        final adjusted = intended.copyWith(
          baseOffset: patch.transformPosition(intended.baseOffset),
          extentOffset: patch.transformPosition(intended.extentOffset),
        );
        document.compose(patch, ChangeSource.local);
        updateSelection(adjusted, ChangeSource.local);
      }
    }
    if (effectiveData is Delta &&
        effectiveData.operations.length == 1 &&
        effectiveData.operations.single.attributes?[MarkdownParagraphBoundaries
                .key] ==
            1) {
      if (MarkdownParagraphBoundaries.range(before, index)?.start == index) {
        _resetNewParagraphAlignment(index);
      }
      _resetNewParagraphAlignment(index + insertedLength);
    }
    repairEditorTrailingNewlineAlignment(
      controller: this,
      before: before,
      insertedData: effectiveData,
      replacedLength: len,
      selection: effectiveSelection,
    );
    if (continuationStyle != null) toggledStyle = continuationStyle;
    if (effectiveData is! String || effectiveData.isEmpty) return;

    final formatting = Delta();
    var formattingOffset = 0;
    var sourceOffset = 0;
    while (sourceOffset < effectiveData.length) {
      final newline = effectiveData.indexOf('\n', sourceOffset);
      final end = newline < 0 ? effectiveData.length : newline;
      if (end > sourceOffset) {
        final start = index + sourceOffset;
        if (start > formattingOffset) {
          formatting.retain(start - formattingOffset);
        }
        final insertedUrl = preservesLink
            ? document
                  .collectStyle(start, end - sourceOffset)
                  .attributes[Attribute.link.key]
                  ?.value
            : null;
        final identity = _continuedLinkIdentity(
          before,
          index,
          len,
          insertedUrl,
        );
        // 在两条同址用户链接之间输入时，Quill 会继承相同的 URL。
        // 缺少唯一来源时仅保留新文字，不能新建站内链接。
        final ambiguousUserLink =
            insertedUrl is String &&
            insertedUrl.startsWith('/users/') &&
            !isSourceUserLink(insertedUrl, identity);
        formatting.retain(end - sourceOffset, {
          ...?multilineStyle.toJson(),
          // 从链接首字开始替换时，Quill 只看到左侧普通正文。
          if (inherited != null) Attribute.link.key: inherited.url,
          MarkdownDeltaCodec.literalTextAttribute: true,
          Attribute.color.key: inputColor,
          if (hasInputFont) Attribute.font.key: inputFont,
          // Quill 续写只继承公开 link 属性；仅明确位于同一原链接的
          // String 输入补回来源，外来 Delta 与相邻独立链接不能猜测合并。
          markdownLinkIdentityKey: ambiguousUserLink ? null : identity,
          // Literal typing must not acquire Quill's automatically detected
          // links. Existing links and explicitly enabled input marks survive.
          if (!preservesLink || ambiguousUserLink) Attribute.link.key: null,
        });
        formattingOffset = start + end - sourceOffset;
      }
      if (newline < 0) break;
      sourceOffset = newline + 1;
    }
    if (formatting.isNotEmpty) {
      document.compose(formatting, ChangeSource.local);
    }
    toggledStyle = Style.attr({
      ...toggledStyle.attributes,
      ...multilineStyle.attributes,
    });
  }

  EditorLinkSource? _implicitLink(Delta before, int index, int length) {
    if (length == 0) {
      // 输入法可能只送出拼音新增的一段。链接末尾只有正在组词的前缀
      // 完整属于同一来源时才能续写，选词后的普通输入仍留在链接外。
      final range = readComposingRange?.call();
      if (range != null &&
          range.isValid &&
          range.start < index &&
          index < range.end) {
        return findEditorLinkSource(before, range.start, index - range.start);
      }
      final style = document.collectStyle(index, 0);
      if (style.attributes[Attribute.link.key]?.value == null) return null;
    }
    return findEditorLinkSource(before, index, length);
  }

  Object? _continuedLinkIdentity(
    Delta before,
    int index,
    int length,
    Object? insertedUrl,
  ) {
    if (insertedUrl is! String) {
      return _implicitLink(before, index, length)?.identity;
    }
    return findEditorLinkSource(
      before,
      index,
      length,
      requestedUrl: insertedUrl,
    )?.identity;
  }

  static bool _containsEmbed(Object? data) => switch (data) {
    Embeddable() => true,
    Delta value => value.operations.any(
      (operation) => operation.isInsert && operation.data is Map,
    ),
    _ => false,
  };

  Object? _plainNewline(Object? data, int index) {
    if (data != '\n') return null;
    final attributes =
        (_actualLineStyle(index) ?? document.collectStyle(index, 0)).attributes;
    if (attributes.containsKey('header') ||
        attributes.containsKey('list') ||
        attributes.containsKey('code-block') ||
        attributes.containsKey('indent')) {
      return null;
    }
    // Quill's string insertion exits an empty quote/aligned line without
    // inserting anything. An explicit Delta keeps the user's Enter literal.
    final startsParagraph =
        attributes['blockquote']?.value != true &&
        !HardwareKeyboard.instance.isShiftPressed;
    final range = MarkdownParagraphBoundaries.range(document.toDelta(), index);
    return Delta()..insert('\n', {
      if (attributes['blockquote']?.value == true) 'blockquote': true,
      if (startsParagraph) MarkdownParagraphBoundaries.key: 1,
      if ((!startsParagraph || range?.start != index) &&
          attributes['align']?.value != null)
        'align': attributes['align']!.value,
    });
  }

  void _resetNewParagraphAlignment(int position) {
    final delta = document.toDelta();
    final range = MarkdownParagraphBoundaries.range(delta, position);
    if (range == null) return;
    final patch = Delta();
    var offset = 0;
    var patched = 0;
    for (final operation in delta.operations) {
      if (operation.data case final String text) {
        for (var index = 0; index < text.length; index++) {
          final at = offset + index;
          if (text[index] == '\n' &&
              at >= range.start &&
              at < range.end &&
              operation.attributes?['align'] != null) {
            if (at > patched) patch.retain(at - patched);
            patch.retain(1, {'align': null});
            patched = at + 1;
          }
        }
      }
      offset += operation.length!;
    }
    if (patch.isNotEmpty) document.compose(patch, ChangeSource.local);
  }
}
