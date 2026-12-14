import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/internal_reference.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_link_input.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_link_target.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_task_tray.dart';

class EditorLinkInputTray extends StatefulWidget {
  const EditorLinkInputTray({
    required this.controller,
    required this.target,
    required this.enabled,
    required this.onBack,
    required this.onClose,
    super.key,
  });

  final QuillController controller;
  final EditorLinkTarget target;
  final bool enabled;
  final VoidCallback onBack;
  final VoidCallback onClose;

  @override
  State<EditorLinkInputTray> createState() => _EditorLinkInputTrayState();
}

class _EditorLinkInputTrayState extends State<EditorLinkInputTray> {
  static final _lineBreaks = FilteringTextInputFormatter.deny(
    RegExp(r'[\r\n]+'),
    replacementString: ' ',
  );

  late final _address = TextEditingController(text: widget.target.url);
  late final _display = TextEditingController(text: widget.target.text);
  late final _inputs = Listenable.merge([_address, _display]);
  final _addressFocus = FocusNode();
  final _displayFocus = FocusNode();
  final _scroll = ScrollController();
  String? _error;
  bool _submitted = false;

  bool get _composing =>
      !_address.value.composing.isCollapsed ||
      !_display.value.composing.isCollapsed;

  @override
  void initState() {
    super.initState();
    // 快捷键进入时正文仍有焦点，autofocus 不会主动接管。
    _addressFocus.requestFocus();
  }

  @override
  void dispose() {
    _address.dispose();
    _display.dispose();
    _addressFocus.dispose();
    _displayFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _focusError(FocusNode focus) {
    focus.requestFocus();
    // 新的错误会改变滚动范围。布局完成后定位首尾字段，包含浮动标签和提示；
    // jumpTo 同时终止原输入框尚未结束的光标跟随滚动。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      position.jumpTo(
        focus == _addressFocus
            ? position.minScrollExtent
            : position.maxScrollExtent,
      );
    });
  }

  void _apply({bool remove = false}) {
    if (!widget.enabled || widget.target.blocked || _composing) return;
    final link = resolveEditorLinkInput(_address.text);
    if (!remove && link.url == null) {
      setState(() => _submitted = true);
      _focusError(_addressFocus);
      return;
    }
    final error = widget.target.apply(
      widget.controller,
      address: remove ? null : link.url,
      display: remove ? null : _display.text,
    );
    if (error != null) {
      setState(() => _error = error);
      _focusError(_displayFocus);
      return;
    }
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () {
        if (!_composing) widget.onClose();
      },
    },
    child: TextFieldTapRegion(
      child: ListenableBuilder(
        listenable: _inputs,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) =>
              _buildTray(context, constraints.maxWidth),
        ),
      ),
    ),
  );

  Widget _buildTray(BuildContext context, double width) {
    final tokens = context.wenyouTokens;
    final editing = widget.target.url != null;
    final largeFields = MediaQuery.textScalerOf(context).scale(16) >= 21;
    final compactHeader = width < 420 && largeFields;
    final stacked = width - 2 * tokens.space8 < 420 || largeFields;
    final link = resolveEditorLinkInput(_address.text);
    final portal =
        link.url != null && parseInternalReference(link.url!) != null;
    final address = TextField(
      focusNode: _addressFocus,
      controller: _address,
      keyboardType: TextInputType.url,
      // Flutter 单行框先删除 LF 再调用自定义格式化器，会把两个网址拼成一个。
      minLines: 1,
      maxLines: 2,
      inputFormatters: [_lineBreaks],
      autocorrect: false,
      textInputAction: TextInputAction.next,
      onEditingComplete: () {
        if (_composing) return;
        // 只选中原来的名称。回头修正地址时，保留已输入的名称和光标。
        if (_display.text.isNotEmpty && _display.text == widget.target.text) {
          _display.selection = TextSelection(
            baseOffset: 0,
            extentOffset: _display.text.length,
          );
        }
        _displayFocus.requestFocus();
      },
      decoration: InputDecoration(
        isDense: true,
        labelText: '链接地址',
        hintText: '粘贴链接…',
        errorText: _submitted ? link.error : null,
        errorMaxLines: 2,
        helperText: link.extracted ? '将使用链接：${link.url}' : null,
        helperMaxLines: 3,
      ),
      onChanged: (_) => _error = null,
    );
    final display = TextField(
      focusNode: _displayFocus,
      controller: _display,
      minLines: 1,
      maxLines: 2,
      keyboardType: TextInputType.text,
      inputFormatters: [_lineBreaks],
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        isDense: true,
        labelText: '显示文字',
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: widget.target.text.isNotEmpty
            ? '留空保留原文'
            : portal
            ? '留空使用$internalReferenceDefaultLabel'
            : '留空使用链接地址',
        errorText: _error,
        errorMaxLines: 2,
      ),
      onChanged: (_) => _error = null,
      // 默认完成动作会先清除合成区并失焦，不能用 onSubmitted 判断拼音是否已上屏。
      onEditingComplete: _apply,
    );
    final canApply = widget.enabled && !widget.target.blocked && !_composing;
    final remove = canApply ? () => _apply(remove: true) : null;
    return EditorTaskTray(
      scrollController: _scroll,
      compactHeader: compactHeader,
      largeFields: largeFields,
      title: editing ? '编辑链接' : '插入链接',
      onBack: widget.onBack,
      onInsert: _apply,
      insertEnabled: canApply,
      insertKey: const Key('editor-link-insert'),
      showInsertIcon: !editing,
      confirmLabel: editing ? '保存' : '插入',
      headerAction: !editing
          ? null
          : compactHeader
          ? IconButton(
              tooltip: '移除链接',
              onPressed: remove,
              icon: const WenyouIcon(WenyouIconIds.actionUnlink),
            )
          : TextButton(onPressed: remove, child: const Text('移除链接')),
      child: widget.target.blocked
          ? Semantics(liveRegion: true, child: const Text('请选择普通文字或整条外链'))
          : stacked
          ? Column(
              children: [
                address,
                SizedBox(height: largeFields ? tokens.space16 : tokens.space8),
                display,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: address),
                SizedBox(width: tokens.space8),
                Expanded(child: display),
              ],
            ),
    );
  }
}
