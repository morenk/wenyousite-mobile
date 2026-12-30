import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_dice_contract.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_dice_presets.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_task_tray.dart';

typedef EditorDiceInputErrors = ({
  String? quantity,
  String? sides,
  String? modifier,
});

const noEditorDiceInputErrors = (quantity: null, sides: null, modifier: null);

final _digits = RegExp(r'^\d+$');

int? _unsigned(String input) {
  final value = input.trim();
  return _digits.hasMatch(value) ? int.tryParse(value, radix: 10) : null;
}

int? _modifier(String input) {
  final value = input.trim();
  return value.isEmpty ? 0 : int.tryParse(value, radix: 10);
}

EditorDiceInputErrors validateEditorDiceInputs({
  required String quantity,
  required String sides,
  required String modifier,
}) {
  final parsedQuantity = _unsigned(quantity);
  final parsedSides = _unsigned(sides);
  final parsedModifier = _modifier(modifier);
  return (
    quantity:
        parsedQuantity == null ||
            parsedQuantity < MarkdownDiceContract.minimumQuantity ||
            parsedQuantity > MarkdownDiceContract.maximumQuantity
        ? '需为 1～100'
        : null,
    sides:
        parsedSides == null ||
            parsedSides < MarkdownDiceContract.minimumSides ||
            parsedSides > MarkdownDiceContract.maximumSides
        ? '需为 2～1000'
        : null,
    modifier:
        parsedModifier == null ||
            parsedModifier < -MarkdownDiceContract.maximumModifierMagnitude ||
            parsedModifier > MarkdownDiceContract.maximumModifierMagnitude
        ? '需为 -10000～10000'
        : null,
  );
}

bool hasEditorDiceInputErrors(EditorDiceInputErrors errors) =>
    errors.quantity != null || errors.sides != null || errors.modifier != null;

String? canonicalDiceNotation({
  required String quantity,
  required String sides,
  required String modifier,
}) {
  final parsedQuantity = _unsigned(quantity);
  final parsedSides = _unsigned(sides);
  final parsedModifier = _modifier(modifier);
  if (parsedQuantity == null || parsedSides == null || parsedModifier == null) {
    return null;
  }
  final modifierSuffix = switch (parsedModifier) {
    > 0 => '+$parsedModifier',
    < 0 => '$parsedModifier',
    _ => '',
  };
  return MarkdownDiceContract.normalizeNotation(
    '${parsedQuantity}d$parsedSides$modifierSuffix',
  );
}

class EditorDiceInputTray extends StatefulWidget {
  const EditorDiceInputTray({
    required this.quantityController,
    required this.sidesController,
    required this.modifierController,
    required this.errors,
    required this.currentCount,
    required this.editable,
    required this.insertEnabled,
    required this.onBack,
    required this.onConfirm,
    required this.onInputChanged,
    this.accountId,
    super.key,
  });

  final TextEditingController quantityController;
  final TextEditingController sidesController;
  final TextEditingController modifierController;
  final EditorDiceInputErrors errors;
  final int currentCount;
  final bool editable;
  final bool insertEnabled;
  final VoidCallback onBack;
  final ValueChanged<EditorDiceInputErrors> onConfirm;
  final VoidCallback onInputChanged;
  final String? accountId;

  @override
  State<EditorDiceInputTray> createState() => _EditorDiceInputTrayState();
}

class _EditorDiceInputTrayState extends State<EditorDiceInputTray> {
  late final FocusNode _quantityFocusNode;
  late final FocusNode _sidesFocusNode;
  late final FocusNode _modifierFocusNode;
  late final Listenable _inputs;

  @override
  void initState() {
    super.initState();
    _quantityFocusNode = FocusNode(debugLabel: 'dice quantity');
    _sidesFocusNode = FocusNode(debugLabel: 'dice sides');
    _modifierFocusNode = FocusNode(debugLabel: 'dice modifier');
    _inputs = Listenable.merge([
      widget.quantityController,
      widget.sidesController,
      widget.modifierController,
    ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final text = widget.quantityController.text;
      widget.quantityController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: text.length,
      );
      _quantityFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _quantityFocusNode.dispose();
    _sidesFocusNode.dispose();
    _modifierFocusNode.dispose();
    super.dispose();
  }

  bool get _composing {
    for (final controller in [
      widget.quantityController,
      widget.sidesController,
      widget.modifierController,
    ]) {
      final range = controller.value.composing;
      if (range.isValid && !range.isCollapsed) return true;
    }
    return false;
  }

  void _confirm() {
    if (_composing || !widget.insertEnabled) return;
    final errors = validateEditorDiceInputs(
      quantity: widget.quantityController.text,
      sides: widget.sidesController.text,
      modifier: widget.modifierController.text,
    );
    widget.onConfirm(errors);
    if (!hasEditorDiceInputErrors(errors)) return;
    final field = errors.quantity != null
        ? _quantityFocusNode
        : errors.sides != null
        ? _sidesFocusNode
        : _modifierFocusNode;
    field.requestFocus();
    // 字段已有焦点但被手动滚出托盘时，重复 requestFocus 不会让它回到视口。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !field.hasFocus) return;
      final context = field.context;
      if (context != null) Scrollable.ensureVisible(context, alignment: .5);
    });
  }

  Future<void> _openPresets() async {
    final account = widget.accountId;
    if (account == null || _composing) return;
    final notation = await showEditorDicePresets(
      context,
      account,
      canonicalDiceNotation(
        quantity: widget.quantityController.text,
        sides: widget.sidesController.text,
        modifier: widget.modifierController.text,
      ),
    );
    if (!mounted ||
        widget.accountId != account ||
        !widget.editable ||
        notation == null ||
        MarkdownDiceContract.normalizeNotation(notation) != notation) {
      return;
    }
    final fields = RegExp(r'^(\d+)d(\d+)([+-]\d+)?$').firstMatch(notation)!;
    widget.quantityController.text = fields[1]!;
    widget.sidesController.text = fields[2]!;
    widget.modifierController.text = fields[3] ?? '0';
    widget.onInputChanged();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () {
        if (!_composing) widget.onBack();
      },
    },
    child: _buildForm(context),
  );

  Widget _buildForm(BuildContext context) {
    final tokens = context.wenyouTokens;
    final quantityField = _DiceNumberField(
      key: const Key('editor-dice-quantity'),
      controller: widget.quantityController,
      focusNode: _quantityFocusNode,
      label: WenyouElementContract.diceQuantityLabel,
      error: widget.errors.quantity,
      autofocus: true,
      signed: false,
      textInputAction: TextInputAction.next,
      onChanged: widget.onInputChanged,
      onSubmitted: _sidesFocusNode.requestFocus,
    );
    final sidesField = _DiceNumberField(
      key: const Key('editor-dice-sides'),
      controller: widget.sidesController,
      focusNode: _sidesFocusNode,
      label: WenyouElementContract.diceSidesLabel,
      error: widget.errors.sides,
      signed: false,
      textInputAction: TextInputAction.next,
      onChanged: widget.onInputChanged,
      onSubmitted: _modifierFocusNode.requestFocus,
    );
    final modifierField = _DiceNumberField(
      key: const Key('editor-dice-modifier'),
      controller: widget.modifierController,
      focusNode: _modifierFocusNode,
      label: WenyouElementContract.diceModifierLabel,
      error: widget.errors.modifier,
      signed: true,
      textInputAction: TextInputAction.done,
      onChanged: widget.onInputChanged,
      onSubmitted: _confirm,
    );
    return ListenableBuilder(
      listenable: _inputs,
      builder: (context, _) => EditorTaskTray(
        title: WenyouElementContract.diceInsertionTitle,
        headerAction: widget.accountId == null
            ? null
            : IconButton(
                tooltip: '常用骰子',
                onPressed: widget.editable && !_composing ? _openPresets : null,
                icon: const WenyouIcon(WenyouIconIds.actionBookmark),
              ),
        headerSupport: _buildHeaderSupport(context),
        onBack: widget.onBack,
        onInsert: _confirm,
        insertEnabled: widget.insertEnabled && !_composing,
        insertKey: const Key('editor-dice-insert'),
        showInsertIcon: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useTwoRows =
                constraints.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(16) >= 24;
            final fields = useTwoRows
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: quantityField),
                          _diceSeparator(context),
                          Expanded(child: sidesField),
                        ],
                      ),
                      SizedBox(height: tokens.space8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: constraints.maxWidth * .55,
                          child: modifierField,
                        ),
                      ),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 8, child: quantityField),
                      _diceSeparator(context),
                      Expanded(flex: 11, child: sidesField),
                      SizedBox(width: tokens.space8),
                      Expanded(flex: 10, child: modifierField),
                    ],
                  );
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                fields,
                SizedBox(height: tokens.space8),
                _DiceQuickSidesRail(
                  availableWidth: constraints.maxWidth,
                  controller: widget.sidesController,
                  focusNode: _sidesFocusNode,
                  onChanged: widget.onInputChanged,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeaderSupport(BuildContext context) {
    final tokens = context.wenyouTokens;
    final maximum = MarkdownDiceContract.maximumNodesPerPost;
    final firstError = _firstDiceError(widget.errors);
    final notation = canonicalDiceNotation(
      quantity: widget.quantityController.text,
      sides: widget.sidesController.text,
      modifier: widget.modifierController.text,
    );
    late final String visibleText;
    late final String semanticLabel;
    late final Color color;
    late final Key key;
    if (widget.currentCount >= maximum) {
      visibleText = '已达 $maximum/$maximum，请先删除一个骰子';
      semanticLabel = '当前正文已达 $maximum/$maximum，请先删除一个骰子';
      color = Theme.of(context).colorScheme.error;
      key = const Key('editor-dice-limit');
    } else if (!widget.insertEnabled) {
      visibleText = widget.editable ? '正文已发生变化，请重新选择文字' : '当前不可编辑';
      semanticLabel = visibleText;
      color = Theme.of(context).colorScheme.error;
      key = const Key('editor-dice-status');
    } else if (firstError != null) {
      visibleText = MediaQuery.textScalerOf(context).scale(16) >= 24
          ? firstError.replaceFirst(' ', '\n')
          : firstError;
      semanticLabel = '$firstError；当前正文 ${widget.currentCount}/$maximum';
      color = Theme.of(context).colorScheme.error;
      key = const Key('editor-dice-status');
    } else if (notation == null) {
      visibleText = '表达式未完成 · ${widget.currentCount}/$maximum';
      semanticLabel = '骰子表达式未完成；当前正文 ${widget.currentCount}/$maximum';
      color = tokens.mutedText;
      key = const Key('editor-dice-status');
    } else {
      visibleText = '$notation = ? · ${widget.currentCount}/$maximum';
      semanticLabel = '骰子预览 $notation，待掷；当前正文 ${widget.currentCount}/$maximum';
      color = tokens.mutedText;
      key = const Key('editor-dice-status');
    }
    return Semantics(
      key: key,
      liveRegion: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Text(
        visibleText,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.wenyouCaption.copyWith(
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _diceSeparator(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: tokens.space4),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: tokens.minimumTouchTarget),
        child: Align(
          alignment: Alignment.center,
          widthFactor: 1,
          child: Text(
            'd',
            style: Theme.of(
              context,
            ).textTheme.wenyouUtilityRowTitle.copyWith(color: tokens.mutedText),
          ),
        ),
      ),
    );
  }
}

String? _firstDiceError(EditorDiceInputErrors errors) {
  if (errors.quantity != null) {
    return '${WenyouElementContract.diceQuantityLabel}${errors.quantity}';
  }
  if (errors.sides != null) {
    return '${WenyouElementContract.diceSidesLabel}${errors.sides}';
  }
  if (errors.modifier != null) {
    return '${WenyouElementContract.diceModifierLabel}${errors.modifier}';
  }
  return null;
}

class _DiceQuickSidesRail extends StatelessWidget {
  const _DiceQuickSidesRail({
    required this.availableWidth,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final double availableWidth;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final selectedSides = _unsigned(controller.text);
    const presets = WenyouElementContract.diceQuickSides;
    final gap =
        ((availableWidth - presets.length * tokens.minimumTouchTarget) /
                (presets.length - 1))
            .clamp(1.0, tokens.space4);
    return Semantics(
      key: const Key('editor-dice-quick-sides'),
      container: true,
      label: '常用面数',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: gap,
          children: [
            for (final sides in presets)
              ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: tokens.minimumTouchTarget,
                  minHeight: tokens.minimumTouchTarget,
                ),
                child: ChoiceChip(
                  key: ValueKey('editor-dice-quick-d$sides'),
                  padding: EdgeInsets.zero,
                  labelPadding: EdgeInsets.symmetric(horizontal: tokens.space4),
                  showCheckmark: false,
                  label: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: tokens.minimumTouchTarget - 2 * tokens.space8,
                    ),
                    child: Text(
                      'd$sides',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .wenyouUtilityCompactBody
                          .copyWith(
                            fontWeight: selectedSides == sides
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                    ),
                  ),
                  selected: selectedSides == sides,
                  onSelected: (_) => _select(sides),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _select(int sides) {
    controller.value = TextEditingValue(
      text: '$sides',
      selection: TextSelection.collapsed(offset: '$sides'.length),
    );
    onChanged();
    focusNode.requestFocus();
  }
}

class _DiceNumberField extends StatelessWidget {
  const _DiceNumberField({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.error,
    required this.signed,
    required this.textInputAction,
    required this.onChanged,
    required this.onSubmitted,
    this.autofocus = false,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final String? error;
  final bool signed;
  final bool autofocus;
  final TextInputAction textInputAction;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final decorationTheme = Theme.of(context).inputDecorationTheme;
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: TextInputType.numberWithOptions(signed: signed),
      textInputAction: textInputAction,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.wenyouUtilityBody,
      // 先保留输入再校验，避免将 1.2、10000 面等错误输入拼接或截断成有效值。
      minLines: 1,
      maxLines: 2,
      inputFormatters: [
        FilteringTextInputFormatter.deny(
          RegExp(r'\r\n?|\n'),
          replacementString: ' ',
        ),
      ],
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        contentPadding: EdgeInsets.symmetric(
          horizontal: tokens.space12,
          vertical: tokens.space12,
        ),
        enabledBorder: error == null ? null : decorationTheme.errorBorder,
        focusedBorder: error == null
            ? null
            : decorationTheme.focusedErrorBorder,
      ),
      onChanged: (_) => onChanged(),
      onEditingComplete: onSubmitted,
    );
  }
}
