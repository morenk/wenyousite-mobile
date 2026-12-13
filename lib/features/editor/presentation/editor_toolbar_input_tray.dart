import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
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
    RegExp(r'\r\n?|\n'),
    replacementString: ' ',
  );

  late final _address = TextEditingController(text: widget.target.url);
  late final _display = TextEditingController(text: widget.target.text);
  String? _error;
  bool _submitted = false;

  @override
  void dispose() {
    _address.dispose();
    _display.dispose();
    super.dispose();
  }

  void _apply({bool remove = false}) {
    if (!widget.enabled || widget.target.blocked) return;
    final link = resolveEditorLinkInput(_address.text);
    if (!remove && link.url == null) {
      setState(() => _submitted = true);
      return;
    }
    final error = widget.target.apply(
      widget.controller,
      address: remove ? null : link.url,
      display: remove ? null : _display.text,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final editing = widget.target.url != null;
    final link = resolveEditorLinkInput(_address.text);
    final portal =
        link.url != null && parseInternalReference(link.url!) != null;
    final address = TextField(
      controller: _address,
      autofocus: true,
      keyboardType: TextInputType.url,
      // Flutter 单行框先删除 LF 再调用自定义格式化器，会把两个网址拼成一个。
      minLines: 1,
      maxLines: 2,
      inputFormatters: [_lineBreaks],
      autocorrect: false,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        isDense: true,
        labelText: '链接地址',
        hintText: '粘贴链接…',
        errorText: _submitted ? link.error : null,
        errorMaxLines: 2,
        helperText: link.extracted ? '将使用链接：${link.url}' : null,
        helperMaxLines: 3,
      ),
      onChanged: (_) => setState(() => _error = null),
    );
    final display = TextField(
      controller: _display,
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
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      onSubmitted: (_) => _apply(),
    );
    return EditorTaskTray(
      title: editing ? '编辑链接' : '插入链接',
      onBack: widget.onBack,
      onInsert: _apply,
      insertEnabled: widget.enabled && !widget.target.blocked,
      insertKey: const Key('editor-link-insert'),
      showInsertIcon: !editing,
      confirmLabel: editing ? '保存' : '插入',
      headerAction: editing
          ? TextButton(
              onPressed: widget.enabled ? () => _apply(remove: true) : null,
              child: const Text('移除链接'),
            )
          : null,
      child: widget.target.blocked
          ? Semantics(liveRegion: true, child: const Text('请选择整条链接或一段普通文字'))
          : LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 420 ||
                    MediaQuery.textScalerOf(context).scale(16) >= 21) {
                  return Column(
                    children: [
                      address,
                      SizedBox(height: tokens.space8),
                      display,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: address),
                    SizedBox(width: tokens.space8),
                    Expanded(child: display),
                  ],
                );
              },
            ),
    );
  }
}
