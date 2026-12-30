import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/editor_toolbar_layout.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_alignment.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_dice_contract.dart';
import 'package:wenyousite_mobile/core/widgets/editor_tool_icon.dart';
import 'package:wenyousite_mobile/core/widgets/writing_length_hint.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_capabilities.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_dice_input_tray.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_dice_target.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_format_policy.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_heading_tray.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_keyboard_shortcuts.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_link_target.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_more_tray.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_tool_area.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar_buttons.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar_input_tray.dart';
import 'package:wenyousite_mobile/features/editor/presentation/literal_text_quill_controller.dart';

export 'package:wenyousite_mobile/features/editor/presentation/editor_capabilities.dart'
    show WenyouEditorCapabilities;

enum WenyouComposerSurface { page, expandableSheet, inline }

typedef WenyouComposerDock = WenyouEditorToolbar;

typedef _EditorDiceInputValue = ({
  String quantity,
  String sides,
  String modifier,
});

_EditorDiceInputValue get _defaultEditorDiceInput => (
  quantity: '${WenyouElementContract.diceDefaultQuantity}',
  sides: '${WenyouElementContract.diceDefaultSides}',
  modifier: '${WenyouElementContract.diceDefaultModifier}',
);

class WenyouEditorToolbarController extends ChangeNotifier {
  VoidCallback? _closeTray;
  ValueChanged<EditorToolbarShortcut>? _onShortcut;
  bool _trayOpen = false;

  bool get trayOpen => _trayOpen;

  void handleShortcut(EditorToolbarShortcut shortcut) {
    if (!_trayOpen) _onShortcut?.call(shortcut);
  }

  bool closeTray() {
    if (!_trayOpen) return false;
    _closeTray?.call();
    return true;
  }

  void _attach({
    required bool trayOpen,
    required VoidCallback closeTray,
    required ValueChanged<EditorToolbarShortcut> onShortcut,
  }) {
    _trayOpen = trayOpen;
    _closeTray = closeTray;
    _onShortcut = onShortcut;
  }

  void _detach(VoidCallback closeTray) {
    if (_closeTray == closeTray) {
      _closeTray = null;
      _onShortcut = null;
      _trayOpen = false;
    }
  }
}

/// A keyboard-docked WYSIWYG toolbar.
///
/// The core actions never scroll horizontally. Secondary actions expand inside
/// the composer so formatting does not dismiss the IME or lose the selection.
class WenyouEditorToolbar extends StatefulWidget {
  const WenyouEditorToolbar({
    required this.controller,
    required this.onInsertImage,
    required this.onSaveDraft,
    required this.enabled,
    this.onInsertSticker,
    this.onInsertAudio,
    this.onInsertHorizontalRule,
    this.editorFocusNode,
    this.onInteractionChanged,
    this.onColorPickerChanged,
    this.onSubmit,
    this.submitEnabled,
    this.isSubmitting = false,
    this.submitLabel = '发送',
    this.characterCount,
    this.characterLimit,
    this.accountId,
    this.draftStatusLabel,
    this.toolbarController,
    this.surface = WenyouComposerSurface.page,
    this.capabilities = WenyouEditorCapabilities.richMarkdown,
    this.textColor,
    this.textFont = false,
    this.layout = const EditorToolbarLayout.defaults(),
    super.key,
  });

  final QuillController controller;
  final Future<void> Function() onInsertImage;
  final Future<void> Function()? onInsertAudio;
  final Future<void> Function(TextSelection selection)? onInsertSticker;
  final VoidCallback? onInsertHorizontalRule;
  final Future<void> Function() onSaveDraft;
  final bool enabled;
  final FocusNode? editorFocusNode;
  final ValueChanged<bool>? onInteractionChanged;
  final ValueChanged<bool>? onColorPickerChanged;
  final FutureOr<void> Function()? onSubmit;

  /// 冻结正文的重试场景仍可使用原发表按钮，格式操作继续禁用。
  final bool? submitEnabled;
  final bool isSubmitting;
  final String submitLabel;
  final int? characterCount;
  final int? characterLimit;
  final String? accountId;
  final String? draftStatusLabel;
  final WenyouEditorToolbarController? toolbarController;
  final WenyouComposerSurface surface;
  final WenyouEditorCapabilities capabilities;
  final EditorTextColorConfiguration? textColor;
  final bool textFont;
  final EditorToolbarLayout layout;

  @override
  State<WenyouEditorToolbar> createState() => _WenyouEditorToolbarState();
}

class _WenyouEditorToolbarState extends State<WenyouEditorToolbar> {
  _EditorTray _tray = _EditorTray.none;
  bool _colorPickerOpen = false;
  TextSelection? _colorSelection;
  String? _colorDocument;
  EditorTypingStyleSnapshot? _colorTypingStyle;
  late final TextEditingController _diceQuantityController;
  late final TextEditingController _diceSidesController;
  late final TextEditingController _diceModifierController;
  late _EditorDiceInputValue _lastSuccessfulDiceInput;
  EditorLinkTarget? _linkTarget;
  TextSelection? _preservedSelection;
  EditorDiceInputErrors _diceErrors = noEditorDiceInputErrors;
  EditorDiceTarget? _diceTarget;
  Document? _diceSessionDocument;

  @override
  void initState() {
    super.initState();
    _syncTypingColorCapability();
    _lastSuccessfulDiceInput = _defaultEditorDiceInput;
    _diceQuantityController = TextEditingController(
      text: _lastSuccessfulDiceInput.quantity,
    );
    _diceSidesController = TextEditingController(
      text: _lastSuccessfulDiceInput.sides,
    );
    _diceModifierController = TextEditingController(
      text: _lastSuccessfulDiceInput.modifier,
    );
    widget.controller.addListener(_onControllerChanged);
    _syncToolbarController();
  }

  @override
  void didUpdateWidget(covariant WenyouEditorToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTypingColorCapability();
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _lastSuccessfulDiceInput = _defaultEditorDiceInput;
      _diceSessionDocument = null;
    }
    if (oldWidget.controller != widget.controller || !_diceEnabled) {
      _diceTarget = null;
    }
    if (oldWidget.toolbarController != widget.toolbarController) {
      oldWidget.toolbarController?._detach(_closeTray);
      _syncToolbarController();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    widget.toolbarController?._detach(_closeTray);
    _diceQuantityController.dispose();
    _diceSidesController.dispose();
    _diceModifierController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (_diceSessionDocument != null &&
        !identical(_diceSessionDocument, widget.controller.document)) {
      _diceSessionDocument = null;
      _lastSuccessfulDiceInput = _defaultEditorDiceInput;
    }
    _diceTarget = _diceTarget?.afterChange(widget.controller);
    setState(() {});
  }

  void _syncTypingColorCapability() {
    final controller = widget.controller;
    if (controller is LiteralTextQuillController) {
      controller.textColorInputEnabled =
          widget.textColor?.writeEnabled ?? false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final style = EditorFormatSelection(widget.controller);
    final media = MediaQuery.of(context);
    final bottomSafeInset =
        widget.surface == WenyouComposerSurface.expandableSheet &&
            media.viewInsets.bottom == 0
        ? media.viewPadding.bottom
        : 0.0;
    final taskTrayOpen =
        _tray == _EditorTray.link ||
        _tray == _EditorTray.dice ||
        _colorPickerOpen;
    final count = widget.characterCount;
    final limit = widget.characterLimit;
    return Material(
      key: const Key('editor-toolbar-dock'),
      color: tokens.softPanel,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomSafeInset),
        child: Semantics(
          container: true,
          label: '正文格式工具',
          expanded: _tray != _EditorTray.none,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_tray == _EditorTray.none &&
                  count != null &&
                  limit != null &&
                  count <= limit &&
                  WritingLengthHint.nearLimit(count, limit))
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.space12,
                    vertical: tokens.space4,
                  ),
                  child: WritingLengthHint(count: count, limit: limit),
                ),
              _trayContent(context, style),
              if (!taskTrayOpen)
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: tokens.border)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: WenyouEditorContract.toolbarHorizontalPadding,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return _buildToolbarRow(
                          context,
                          style,
                          constraints.maxWidth,
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _showMore =>
      widget.capabilities.hasMoreActions || !widget.layout.isDefault;

  ResolvedEditorToolbarLayout _resolveLayout(double width) =>
      widget.capabilities.resolveToolbar(
        widget.layout,
        width: width,
        showSubmit: widget.onSubmit != null,
        stickerCallback: widget.onInsertSticker != null,
        audioCallback: widget.onInsertAudio != null,
      );

  Widget _buildToolbarRow(
    BuildContext context,
    EditorFormatSelection style,
    double width,
  ) {
    final resolved = _resolveLayout(width);
    final tokens = context.wenyouTokens;
    final row = SizedBox(
      height: tokens.minimumTouchTarget + tokens.space8,
      child: Row(
        key: const Key('editor-toolbar-primary'),
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final tool in resolved.primary)
            if (tool == EditorTool.drafts && widget.layout.isDefault)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: tokens.border)),
                ),
                child: _buildToolButton(tool, style),
              )
            else
              _buildToolButton(tool, style),
          if (_showMore)
            WenyouEditorToolbarButton(
              key: const Key('editor-more'),
              icon: _tray == _EditorTray.none
                  ? WenyouIconIds.editorMore
                  : WenyouIconIds.editorChevronDown,
              label: _tray == _EditorTray.none ? '更多' : '收起更多',
              enabled: widget.enabled,
              selected: _tray != _EditorTray.none,
              onPressed: () => _toggleTray(_EditorTray.more),
            ),
          if (widget.onSubmit != null)
            WenyouEditorSubmitButton(
              enabled: widget.submitEnabled ?? widget.enabled,
              loading: widget.isSubmitting,
              label: widget.submitLabel,
              onPressed: widget.onSubmit!,
            ),
        ],
      ),
    );
    return resolved.dedicatedDraft
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [_buildDedicatedDraftRow(context), row],
          )
        : row;
  }

  Widget _buildToolButton(
    EditorTool tool,
    EditorFormatSelection style, {
    bool expanded = false,
  }) {
    final alignment =
        tool == EditorTool.alignCenter || tool == EditorTool.alignRight
        ? WenyouEditorFormatPolicy.alignmentSelection(
            widget.controller,
            imageAlignment: widget.capabilities.imageAlignment,
          )
        : null;
    final inline = switch (tool) {
      EditorTool.bold => Attribute.bold,
      EditorTool.italic => Attribute.italic,
      EditorTool.inlineCode => Attribute.inlineCode,
      EditorTool.strike => Attribute.strikeThrough,
      _ => null,
    };
    final selected = switch (tool) {
      EditorTool.heading => style.hasHeading || _tray == _EditorTray.heading,
      EditorTool.quote => style.hasQuote,
      EditorTool.alignCenter =>
        alignment?.alignment == WenyouTextAlignment.center,
      EditorTool.alignRight =>
        alignment?.alignment == WenyouTextAlignment.right,
      _ => inline != null && style.inlineActive(inline),
    };
    final FutureOr<void> Function() action = switch (tool) {
      EditorTool.heading => () => _toggleTray(_EditorTray.heading),
      EditorTool.bold ||
      EditorTool.italic ||
      EditorTool.inlineCode ||
      EditorTool.strike => () => _toggleInlineTool(tool),
      EditorTool.quote => () => _runFormattingAction(
        () => _toggle(Attribute.blockQuote),
      ),
      EditorTool.image => () => _runExternal(widget.onInsertImage),
      EditorTool.audio => () => _runExternal(widget.onInsertAudio!),
      EditorTool.sticker => () => _runSelectionExternal(
        widget.onInsertSticker!,
      ),
      EditorTool.drafts => () => _runExternal(widget.onSaveDraft),
      EditorTool.link => _openLinkTray,
      EditorTool.dice => _openDiceTray,
      EditorTool.horizontalRule => () => _runInsertionAction(
        _insertHorizontalRule,
      ),
      EditorTool.alignCenter ||
      EditorTool.alignRight => () => _runFormattingAction(
        () => WenyouEditorFormatPolicy.applyAlignment(
          widget.controller,
          selected
              ? WenyouTextAlignment.left
              : tool == EditorTool.alignCenter
              ? WenyouTextAlignment.center
              : WenyouTextAlignment.right,
          imageAlignment: widget.capabilities.imageAlignment,
        ),
      ),
    };
    final blockTool = tool == EditorTool.heading || tool == EditorTool.quote;
    final enabled =
        widget.enabled &&
        (!blockTool || style.canFormatBlocks) &&
        (inline == null || style.canFormatText) &&
        (alignment?.canApply ?? true);
    final key = Key(
      'editor-${tool == EditorTool.drafts ? 'content-drafts' : tool.id}',
    );
    final label = tool == EditorTool.drafts ? _draftActionLabel : tool.label;
    return expanded
        ? WenyouEditorTrayButton(
            key: key,
            icon: editorToolIconId(tool),
            label: label,
            enabled: enabled,
            selected: selected,
            onPressed: () => action(),
          )
        : WenyouEditorToolbarButton(
            key: key,
            icon: editorToolIconId(tool),
            label: label,
            enabled: enabled,
            selected: selected,
            onPressed: action,
          );
  }

  Widget _trayContent(BuildContext context, EditorFormatSelection style) {
    final content = switch (_tray) {
      _EditorTray.none => const SizedBox.shrink(),
      _EditorTray.heading => _buildHeadingTray(context, style),
      _EditorTray.more => _buildMoreTray(context, style),
      _EditorTray.link => _buildLinkTray(context),
      _EditorTray.dice => _buildDiceTray(context),
    };
    return content;
  }

  Widget _buildHeadingTray(BuildContext context, EditorFormatSelection style) {
    final tray = WenyouEditorHeadingTray(
      controller: widget.controller,
      enabled: widget.enabled && style.canFormatBlocks,
      headingLevel: style.headingLevel,
      onHeading: _applyHeading,
      onComplete: _closeTray,
      onPickerChanged: (open) {
        if (open) {
          _colorSelection = widget.controller.selection;
          _colorDocument = jsonEncode(
            widget.controller.document.toDelta().toJson(),
          );
          final controller = widget.controller;
          _colorTypingStyle = controller is LiteralTextQuillController
              ? controller.captureTypingStyle()
              : null;
        } else {
          // HeadingTray 已在应用／取消时恢复原位置及输入状态。
          _colorSelection = null;
          _colorDocument = null;
          _colorTypingStyle = null;
        }
        setState(() => _colorPickerOpen = open);
        widget.onColorPickerChanged?.call(open);
        widget.onInteractionChanged?.call(true);
      },
      focusNode: widget.editorFocusNode,
      textColor: widget.textColor,
      textFont: widget.textFont,
    );
    final available = EditorToolArea.heightOf(context);
    // 取色盘已有自身约束且隐藏主栏；普通 T 托盘必须给主栏保留空间。
    if (available == null) return tray;
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _resolveLayout(
          constraints.maxWidth -
              WenyouEditorContract.toolbarHorizontalPadding * 2,
        );
        final tokens = context.wenyouTokens;
        final primaryHeight = tokens.minimumTouchTarget + tokens.space8;
        final reserved = _colorPickerOpen
            ? 0
            : primaryHeight * (layout.dedicatedDraft ? 2 : 1);
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: (available - reserved).clamp(0, double.infinity),
          ),
          child: SingleChildScrollView(primary: false, child: tray),
        );
      },
    );
  }

  Widget _buildMoreTray(BuildContext context, EditorFormatSelection style) {
    return LayoutBuilder(
      builder: (context, constraints) => WenyouEditorMoreTray(
        entries: [
          for (final tool in _resolveLayout(
            constraints.maxWidth -
                WenyouEditorContract.toolbarHorizontalPadding * 2,
          ).expanded)
            _buildToolButton(tool, style, expanded: true),
        ],
      ),
    );
  }

  Widget _buildLinkTray(BuildContext context) => EditorLinkInputTray(
    key: const Key('editor-link-tray'),
    target: _linkTarget!,
    controller: widget.controller,
    enabled: widget.enabled,
    onBack: () => _setTray(_EditorTray.more),
    onClose: _closeTray,
  );

  Widget _buildDiceTray(BuildContext context) {
    return EditorDiceInputTray(
      key: const Key('editor-dice-tray'),
      accountId: widget.accountId,
      quantityController: _diceQuantityController,
      sidesController: _diceSidesController,
      modifierController: _diceModifierController,
      errors: _diceErrors,
      currentCount: MarkdownDiceContract.countDeltaNodes(
        widget.controller.document.toDelta(),
      ),
      editable: _diceEnabled,
      insertEnabled:
          _diceEnabled && (_diceTarget?.canInsert(widget.controller) ?? false),
      onBack: () => _setTray(_EditorTray.more),
      onConfirm: _insertDice,
      onInputChanged: _clearDiceErrors,
    );
  }

  void _toggleTray(_EditorTray requested) {
    _setTray(
      _tray == requested ||
              (_tray != _EditorTray.none && requested == _EditorTray.more)
          ? _EditorTray.none
          : requested,
    );
  }

  void _setTray(_EditorTray tray) {
    if (tray != _EditorTray.dice) _diceTarget = null;
    if (tray != _EditorTray.heading) {
      if (_colorSelection != null &&
          _colorDocument ==
              jsonEncode(widget.controller.document.toDelta().toJson())) {
        final controller = widget.controller;
        if (controller is LiteralTextQuillController) {
          controller.restoreToolSelection(
            _colorSelection!,
            snapshot: _colorTypingStyle,
          );
        } else {
          controller.updateSelection(_colorSelection!, ChangeSource.local);
        }
      }
      _colorSelection = null;
      _colorDocument = null;
      _colorTypingStyle = null;
    }
    setState(() {
      _tray = tray;
      if (tray != _EditorTray.link) _linkTarget = null;
      if (tray != _EditorTray.heading) _colorPickerOpen = false;
      _diceErrors = noEditorDiceInputErrors;
    });
    _syncToolbarController();
    widget.onInteractionChanged?.call(tray != _EditorTray.none);
    if (tray != _EditorTray.heading) widget.onColorPickerChanged?.call(false);
    if (tray == _EditorTray.none ||
        tray == _EditorTray.heading ||
        tray == _EditorTray.more) {
      widget.editorFocusNode?.requestFocus();
    }
  }

  void _closeTray() => _setTray(_EditorTray.none);

  void _syncToolbarController() {
    widget.toolbarController?._attach(
      trayOpen: _tray != _EditorTray.none,
      closeTray: _closeTray,
      onShortcut: _handleShortcut,
    );
  }

  void _handleShortcut(EditorToolbarShortcut shortcut) {
    if (!widget.enabled || widget.isSubmitting || widget.controller.readOnly) {
      return;
    }
    final capabilities = widget.capabilities;
    switch (shortcut.tool) {
      case EditorTool.link:
        _openLinkTray();
      case EditorTool.heading:
        if (capabilities.headings) _applyHeading(shortcut.headingLevel!);
      default:
        if (capabilities.inlineStyles) _toggleInlineTool(shortcut.tool);
    }
  }

  void _toggleInlineTool(EditorTool tool) {
    final attribute = switch (tool) {
      EditorTool.bold => Attribute.bold,
      EditorTool.italic => Attribute.italic,
      EditorTool.inlineCode => Attribute.inlineCode,
      EditorTool.strike => Attribute.strikeThrough,
      _ => null,
    };
    if (attribute != null) _runFormattingAction(() => _toggle(attribute));
  }

  void _applyHeading(int selected) {
    WenyouEditorFormatPolicy.applyHeading(widget.controller, selected);
    _setTray(_EditorTray.none);
  }

  void _toggle(Attribute attribute) {
    WenyouEditorFormatPolicy.toggle(widget.controller, attribute);
    widget.editorFocusNode?.requestFocus();
  }

  Widget _buildDedicatedDraftRow(BuildContext context) {
    final tokens = context.wenyouTokens;
    return SizedBox(
      height: tokens.minimumTouchTarget + tokens.space4,
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: EdgeInsets.only(right: tokens.space4),
          child: OutlinedButton.icon(
            key: const Key('editor-content-drafts'),
            onPressed: widget.enabled
                ? () {
                    unawaited(_runExternal(widget.onSaveDraft));
                  }
                : null,
            icon: const WenyouIcon(WenyouIconIds.editorContentDrafts),
            label: Text(_draftActionLabel),
          ),
        ),
      ),
    );
  }

  String get _draftActionLabel => widget.draftStatusLabel == null
      ? '正文草稿'
      : '正文草稿 · ${widget.draftStatusLabel}';

  void _insertHorizontalRule() {
    final callback = widget.onInsertHorizontalRule;
    if (callback != null) {
      callback();
    } else {
      _insertBlockEmbed(
        const Embeddable(MarkdownDeltaCodec.horizontalRuleEmbed, {
          'version': 1,
        }),
      );
    }
    widget.editorFocusNode?.requestFocus();
  }

  void _runFormattingAction(VoidCallback action) {
    action();
    if (mounted) setState(() {});
    widget.editorFocusNode?.requestFocus();
  }

  void _runInsertionAction(VoidCallback action) {
    action();
    _setTray(_EditorTray.none);
  }

  Future<void> _runExternal(Future<void> Function() action) async {
    _preservedSelection = widget.controller.selection;
    final documentSignature = jsonEncode(
      widget.controller.document.toDelta().toJson(),
    );
    widget.onInteractionChanged?.call(true);
    try {
      await action();
    } finally {
      if (mounted) {
        final selection = _preservedSelection;
        if (selection != null &&
            jsonEncode(widget.controller.document.toDelta().toJson()) ==
                documentSignature &&
            selection.end <= widget.controller.document.length - 1) {
          widget.controller.updateSelection(selection, ChangeSource.local);
        }
        _setTray(_EditorTray.none);
        widget.editorFocusNode?.requestFocus();
      }
    }
  }

  Future<void> _runSelectionExternal(
    Future<void> Function(TextSelection selection) action,
  ) {
    final selection = widget.controller.selection;
    return _runExternal(() => action(selection));
  }

  void _openLinkTray() {
    if (!widget.enabled ||
        widget.isSubmitting ||
        widget.controller.readOnly ||
        !widget.capabilities.links) {
      return;
    }
    _linkTarget = EditorLinkTarget.capture(widget.controller);
    if (_linkTarget != null) _setTray(_EditorTray.link);
  }

  bool get _diceEnabled =>
      widget.enabled &&
      widget.capabilities.dice &&
      !widget.isSubmitting &&
      !widget.controller.readOnly;

  void _openDiceTray() {
    if (!_diceEnabled) return;
    if (!identical(_diceSessionDocument, widget.controller.document)) {
      _lastSuccessfulDiceInput = _defaultEditorDiceInput;
      _diceSessionDocument = widget.controller.document;
    }
    _diceTarget = EditorDiceTarget.capture(widget.controller);
    _applyDiceInput(_lastSuccessfulDiceInput);
    _setTray(_EditorTray.dice);
  }

  void _insertDice(EditorDiceInputErrors errors) {
    if (_tray != _EditorTray.dice) return;
    if (!_diceEnabled || _diceTarget == null) {
      setState(() => _diceTarget = null);
      return;
    }
    if (hasEditorDiceInputErrors(errors)) {
      setState(() => _diceErrors = errors);
      return;
    }
    final normalized = canonicalDiceNotation(
      quantity: _diceQuantityController.text,
      sides: _diceSidesController.text,
      modifier: _diceModifierController.text,
    );
    if (normalized == null) return;
    if (!_diceTarget!.insert(widget.controller, normalized)) {
      setState(() {});
      return;
    }
    _lastSuccessfulDiceInput = (
      quantity: '${int.parse(_diceQuantityController.text.trim())}',
      sides: '${int.parse(_diceSidesController.text.trim())}',
      modifier:
          '${int.tryParse(_diceModifierController.text.trim()) ?? WenyouElementContract.diceDefaultModifier}',
    );
    _setTray(_EditorTray.none);
  }

  void _applyDiceInput(_EditorDiceInputValue input) {
    void replace(TextEditingController controller, String value) {
      controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }

    replace(_diceQuantityController, input.quantity);
    replace(_diceSidesController, input.sides);
    replace(_diceModifierController, input.modifier);
  }

  void _clearDiceErrors() {
    if (!hasEditorDiceInputErrors(_diceErrors)) return;
    // 只清除已改正的字段，继续提示下一处错误。
    final errors = validateEditorDiceInputs(
      quantity: _diceQuantityController.text,
      sides: _diceSidesController.text,
      modifier: _diceModifierController.text,
    );
    if (_diceErrors != errors) setState(() => _diceErrors = errors);
  }

  void _insertBlockEmbed(Embeddable embed) {
    final selection = widget.controller.selection;
    final plain = widget.controller.document.toPlainText();
    final documentEnd = widget.controller.document.length - 1;
    final start = selection.start.clamp(0, documentEnd).toInt();
    final end = selection.end.clamp(start, documentEnd).toInt();
    final needsLeadingNewline = start > 0 && plain[start - 1] != '\n';
    final needsTrailingNewline = end >= plain.length || plain[end] != '\n';
    final change = Delta()..retain(start);
    if (end > start) change.delete(end - start);
    if (needsLeadingNewline) change.insert('\n');
    change.insert(embed.toJson());
    if (needsTrailingNewline) {
      change.insert('\n');
    } else {
      change.retain(1, const {
        'header': null,
        'list': null,
        'blockquote': null,
        'indent': null,
      });
    }
    final cursor =
        start +
        (needsLeadingNewline ? 1 : 0) +
        1 +
        (needsTrailingNewline || end < plain.length - 1 ? 1 : 0);
    void insert() {
      widget.controller.compose(change, selection, ChangeSource.local);
      widget.controller.updateSelection(
        TextSelection.collapsed(offset: cursor),
        ChangeSource.local,
      );
    }

    widget.controller.runExplicitEdit(insert);
  }
}

enum _EditorTray { none, heading, more, link, dice }
