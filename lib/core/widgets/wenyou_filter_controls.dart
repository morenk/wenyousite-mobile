import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_selection_menu.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';

export 'wenyou_selection_menu.dart' show WenyouFilterOption;

enum WenyouDropdownFilterAppearance { outlined, quiet, toolbar }

enum WenyouTabPlacement { page, embedded, toolbar }

Color _tabSurface(BuildContext context) {
  // 已访问的主栏会复用子树。即使 Scaffold 显式设置了底色，也要订阅主题变更。
  final theme = Theme.of(context);
  return Scaffold.maybeOf(context)?.widget.backgroundColor ??
      theme.scaffoldBackgroundColor;
}

/// 表单字段与筛选复用同一选项菜单，保留 Form 的校验和重置行为。
class WenyouDropdownFormField<T> extends StatelessWidget {
  const WenyouDropdownFormField({
    required this.options,
    required this.onChanged,
    this.initialValue,
    this.decoration = const InputDecoration(),
    this.hint,
    this.validator,
    this.autovalidateMode,
    super.key,
  });
  final List<WenyouFilterOption<T>> options;
  final ValueChanged<T?>? onChanged;
  final T? initialValue;
  final InputDecoration decoration;
  final Widget? hint;
  final FormFieldValidator<T>? validator;
  final AutovalidateMode? autovalidateMode;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return _SelectionFormField<T>(
      initialValue: initialValue,
      enabled: onChanged != null,
      validator: validator,
      autovalidateMode: autovalidateMode,
      onReset: () => onChanged?.call(initialValue),
      builder: (field) => WenyouSelectionMenu<T>(
        options: options,
        selected: field.value,
        enabled: onChanged != null,
        tooltip: decoration.labelText ?? '选择选项',
        matchAnchorWidth: true,
        onSelected: (value) {
          field.didChange(value);
          onChanged?.call(value);
        },
        anchorBuilder: (context, isOpen) => InputDecorator(
          decoration: decoration.copyWith(
            enabled: onChanged != null,
            errorText: field.errorText,
            suffixIcon: WenyouIcon(
              isOpen
                  ? WenyouIconIds.navigationCollapse
                  : WenyouIconIds.navigationExpand,
              size: 16,
              color: onChanged == null ? tokens.mutedText : tokens.text,
            ),
          ),
          isEmpty: field.value == null,
          isFocused: isOpen,
          child: field.value == null
              ? hint ?? const SizedBox.shrink()
              : Text(
                  options
                          .where((option) => option.value == field.value)
                          .firstOrNull
                          ?.label ??
                      '',
                  style: Theme.of(context).textTheme.wenyouCompactBody.copyWith(
                    color: onChanged == null ? tokens.mutedText : tokens.text,
                  ),
                ),
        ),
      ),
    );
  }
}

class _SelectionFormField<T> extends FormField<T> {
  const _SelectionFormField({
    required super.builder,
    super.initialValue,
    super.enabled,
    super.validator,
    super.autovalidateMode,
    super.onReset,
  });

  @override
  FormFieldState<T> createState() => _SelectionFormFieldState<T>();
}

class _SelectionFormFieldState<T> extends FormFieldState<T> {
  @override
  void didUpdateWidget(covariant _SelectionFormField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 与原 DropdownButtonFormField 保持一致，接收页面回填的新初始值。
    if (oldWidget.initialValue != widget.initialValue) {
      setValue(widget.initialValue);
    }
  }
}

/// Canonical selection for sibling content and page-leading feed categories.
///
/// Pages keep ownership of the selected value and swap their content without
/// installing a [TabBarView]. A page can pair this bar with
/// [WenyouSwipeTabRegion] when its content should also support swipe switching.
class WenyouContentTabs<T> extends StatelessWidget {
  const WenyouContentTabs({
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.semanticsLabel,
    required this.placement,
    this.backgroundColor,
    this.keyPrefix = 'content-tab',
    this.enabled = true,
    super.key,
  });

  final List<WenyouFilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String semanticsLabel;
  final WenyouTabPlacement placement;
  final Color? backgroundColor;
  final String keyPrefix;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tabs = _WenyouAdaptiveTabBar<T>(
      options: options,
      selected: selected,
      onSelected: onSelected,
      semanticsLabel: semanticsLabel,
      keyPrefix: keyPrefix,
      enabled: enabled,
      toolbar: placement == WenyouTabPlacement.toolbar,
    );
    if (placement != WenyouTabPlacement.page) {
      return backgroundColor == null
          ? tabs
          : ColoredBox(color: backgroundColor!, child: tabs);
    }

    return ColoredBox(
      color: backgroundColor ?? _tabSurface(context),
      child: WenyouContentFrame(child: tabs),
    );
  }
}

/// Adds adjacent-tab switching to a page's content region.
///
/// The horizontal recognizer does not claim vertical drags, so feed scrolling
/// and pull-to-refresh remain owned by the child. Keep horizontally scrollable
/// tab bars outside this region when their own drag interaction is required.
class WenyouSwipeTabRegion<T> extends StatefulWidget {
  const WenyouSwipeTabRegion({
    required this.values,
    required this.selected,
    required this.onSelected,
    required this.child,
    this.minimumDragDistance = 48,
    super.key,
  }) : assert(minimumDragDistance > 0);

  final List<T> values;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget child;
  final double minimumDragDistance;

  @override
  State<WenyouSwipeTabRegion<T>> createState() =>
      _WenyouSwipeTabRegionState<T>();
}

class _WenyouSwipeTabRegionState<T> extends State<WenyouSwipeTabRegion<T>>
    with SingleTickerProviderStateMixin {
  late final _shift = AnimationController.unbounded(vsync: this);
  late final _position = _shift.drive(
    Tween(begin: Offset.zero, end: const Offset(1, 0)),
  );
  bool _dragging = false;
  bool _disabled = false;
  double _distance = 0;
  double _start = 0;
  double _width = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disabled = wenyouAnimationsDisabled(context);
    if (_disabled) _shift.value = 0;
  }

  @override
  void didUpdateWidget(covariant WenyouSwipeTabRegion<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    _dragging = false;
    final previous = widget.values.indexOf(oldWidget.selected);
    final current = widget.values.indexOf(widget.selected);
    if (previous < 0 || current < 0 || _disabled) {
      _shift.value = 0;
      return;
    }
    // 连续切栏时缩短行程。实际列表只切换一次，不预建另一栏。
    final direction = current > previous ? 1 : -1;
    _shift.value = direction * (.06 - _shift.value.abs() * .5);
    _settle(WenyouFoundationMotion.standard);
  }

  void _settle(Duration duration) {
    if (_shift.value == 0) return;
    _shift.animateTo(0, duration: duration, curve: wenyouStandardMotionCurve);
  }

  int? _target() {
    final current = widget.values.indexOf(widget.selected);
    if (current < 0 || _distance == 0) return null;
    final next = current + (_distance < 0 ? 1 : -1);
    return next >= 0 && next < widget.values.length ? next : null;
  }

  void _dragStart(DragStartDetails details) {
    _dragging = true;
    _distance = 0;
    _width = math.max(1.0, context.size?.width ?? 1);
    _shift.stop();
    _start = _shift.value;
  }

  void _dragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    _distance += details.primaryDelta ?? 0;
    if (_disabled) return;
    // 手指直接驱动位移，接近上限时逐渐加大阻力。边界不露出虚构页面。
    final limit = math.min(_width * .09, 36.0);
    final follow = _distance.abs() / (_distance.abs() + limit * 2);
    final offset = _target() == null ? 0.0 : _distance.sign * limit / _width;
    _shift.value = _start + (offset - _start) * follow;
  }

  void _finishDrag([DragEndDetails? details]) {
    if (!_dragging) return;
    _dragging = false;
    _settle(WenyouFoundationMotion.fast);
    final target = _target();
    if (details == null || target == null) return;
    final velocity = details.primaryVelocity ?? 0;
    final flick = velocity.abs() >= 550;
    if (flick && velocity.sign != _distance.sign) return;
    final threshold = widget.minimumDragDistance * (flick ? 2 / 3 : 1);
    if (_distance.abs() >= threshold) widget.onSelected(widget.values[target]);
  }

  @override
  void dispose() {
    _shift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 已赢得手势的横拖被系统中断时，Flutter 仍会发送一次 dragEnd。
    // 先处理原始取消事件，避免松开前误切到相邻栏。
    return Listener(
      onPointerCancel: (_) => _finishDrag(),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: _dragStart,
        onHorizontalDragUpdate: _dragUpdate,
        onHorizontalDragCancel: _finishDrag,
        onHorizontalDragEnd: _finishDrag,
        child: ClipRect(
          child: ColoredBox(
            color: _tabSurface(context),
            child: SlideTransition(position: _position, child: widget.child),
          ),
        ),
      ),
    );
  }
}

class _WenyouAdaptiveTabBar<T> extends StatefulWidget {
  const _WenyouAdaptiveTabBar({
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.semanticsLabel,
    required this.keyPrefix,
    required this.enabled,
    required this.toolbar,
  });

  final List<WenyouFilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String semanticsLabel;
  final String keyPrefix;
  final bool enabled;
  final bool toolbar;

  @override
  State<_WenyouAdaptiveTabBar<T>> createState() =>
      _WenyouAdaptiveTabBarState<T>();
}

class _WenyouAdaptiveTabBarState<T> extends State<_WenyouAdaptiveTabBar<T>> {
  final _scrollController = ScrollController();
  bool _revealSelection = false;

  @override
  void didUpdateWidget(covariant _WenyouAdaptiveTabBar<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _revealSelection = oldWidget.selected != widget.selected;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final textTheme = Theme.of(context).textTheme;
    final labelStyle =
        (widget.toolbar
                ? textTheme.wenyouSubsectionTitle
                : textTheme.wenyouLabel)
            .copyWith(fontWeight: FontWeight.w600);
    final labelWidths = [
      for (final option in widget.options)
        _measureLabel(context, option.label, labelStyle),
    ];
    final buttonWidths = [
      for (final width in labelWidths)
        math.max(tokens.minimumTouchTarget, width + tokens.space12 * 2),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticsLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final optionCount = widget.options.length;
          final slotWidth = constraints.maxWidth / optionCount;
          final preferredPadding = widget.toolbar || optionCount == 4
              ? tokens.space8
              : tokens.space12;
          final horizontalPadding =
              optionCount == 4 || (widget.toolbar && optionCount == 2)
              ? math.min(
                  preferredPadding,
                  (slotWidth - labelWidths.reduce(math.max)) / 2,
                )
              : preferredPadding;
          final canFill =
              optionCount >= 2 &&
              optionCount <= 4 &&
              constraints.maxWidth.isFinite &&
              slotWidth >= tokens.minimumTouchTarget &&
              horizontalPadding >= tokens.space4 / 2 &&
              labelWidths.every(
                (width) => width + horizontalPadding * 2 <= slotWidth,
              );
          if (canFill) {
            return _withIndicator(
              List.filled(optionCount, slotWidth),
              Row(
                children: [
                  for (var index = 0; index < optionCount; index++)
                    Expanded(child: _buildButton(index, horizontalPadding)),
                ],
              ),
            );
          }
          _scheduleReveal(buttonWidths, constraints.maxWidth);
          return SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            child: _withIndicator(
              buttonWidths,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var index = 0; index < optionCount; index++)
                    SizedBox(
                      width: buttonWidths[index],
                      child: _buildButton(index, tokens.space12),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // 整行共用一条下划线。仅改变绘制位置，快速改选时从当前帧折返，
  // 不让字体、筛选内容和已滚动的列表参与逐帧布局。
  Widget _withIndicator(List<double> widths, Widget row) {
    final index = widget.options.indexWhere(
      (option) => option.value == widget.selected,
    );
    final tokens = context.wenyouTokens;
    final sign = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return Stack(
      children: [
        row,
        if (index >= 0)
          PositionedDirectional(
            start: 0,
            bottom: 0,
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                tween: Tween(
                  end:
                      widths.take(index).fold<double>(0, (a, b) => a + b) +
                      (widths[index] - tokens.space24) / 2,
                ),
                duration: wenyouMotionDuration(
                  context,
                  WenyouFoundationMotion.standard,
                ),
                curve: wenyouStandardMotionCurve,
                builder: (context, dx, child) => Transform.translate(
                  offset: Offset(sign * dx, 0),
                  child: child,
                ),
                child: Container(
                  key: ValueKey('${widget.keyPrefix}-indicator'),
                  width: tokens.space24,
                  height: 2,
                  decoration: BoxDecoration(
                    color: tokens.brandForeground,
                    borderRadius: BorderRadius.circular(tokens.radiusPill),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildButton(int index, double horizontalPadding) {
    final option = widget.options[index];
    return _ContentTabButton<T>(
      key: ValueKey('${widget.keyPrefix}-${option.keyValue ?? option.value}'),
      option: option,
      toolbar: widget.toolbar,
      horizontalPadding: horizontalPadding,
      selected: option.value == widget.selected,
      onSelected: widget.onSelected,
      enabled: widget.enabled,
    );
  }

  double _measureLabel(BuildContext context, String label, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  void _scheduleReveal(List<double> widths, double viewportWidth) {
    final selectedIndex = widget.options.indexWhere(
      (option) => option.value == widget.selected,
    );
    if (selectedIndex < 0 || !viewportWidth.isFinite) return;
    final animate = _revealSelection && !wenyouAnimationsDisabled(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      final start = widths
          .take(selectedIndex)
          .fold<double>(0, (sum, width) => sum + width);
      final end = start + widths[selectedIndex];
      final visibleStart = _scrollController.offset;
      final visibleEnd = visibleStart + position.viewportDimension;
      var target = visibleStart;
      if (start < visibleStart) {
        target = start;
      } else if (end > visibleEnd) {
        target = end - position.viewportDimension;
      }
      target = target.clamp(0.0, position.maxScrollExtent).toDouble();
      if ((target - visibleStart).abs() > 0.5) {
        if (animate) {
          _scrollController.animateTo(
            target,
            duration: WenyouFoundationMotion.standard,
            curve: wenyouStandardMotionCurve,
          );
        } else {
          _scrollController.jumpTo(target);
        }
      }
    });
  }
}

class _ContentTabButton<T> extends StatelessWidget {
  const _ContentTabButton({
    required this.option,
    required this.toolbar,
    required this.horizontalPadding,
    required this.selected,
    required this.onSelected,
    required this.enabled,
    super.key,
  });

  final WenyouFilterOption<T> option;
  final bool toolbar;
  final double horizontalPadding;
  final bool selected;
  final ValueChanged<T> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: InkWell(
        onTap: enabled ? () => onSelected(option.value) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: tokens.minimumTouchTarget,
            minHeight: tokens.minimumTouchTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Text(
                option.label,
                semanticsLabel: option.semanticsLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style:
                    (toolbar
                            ? Theme.of(context).textTheme.wenyouSubsectionTitle
                            : Theme.of(context).textTheme.wenyouLabel)
                        .copyWith(
                          color: selected
                              ? tokens.brandForeground
                              : tokens.mutedText,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChevron extends StatelessWidget {
  const _FilterChevron({required this.isOpen});

  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final icon = WenyouIcon(
      WenyouIconIds.navigationExpand,
      size: 16,
      color: isOpen ? tokens.brandForeground : tokens.mutedText,
    );
    if (wenyouAnimationsDisabled(context)) {
      return RotatedBox(quarterTurns: isOpen ? 2 : 0, child: icon);
    }
    return AnimatedRotation(
      turns: isOpen ? .5 : 0,
      duration: tokens.feedbackDuration,
      curve: wenyouStandardMotionCurve,
      child: icon,
    );
  }
}

class WenyouDropdownFilter<T> extends StatelessWidget {
  const WenyouDropdownFilter({
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.tooltip,
    this.enabled = true,
    this.appearance = WenyouDropdownFilterAppearance.outlined,
    this.optionKeyPrefix,
    this.selectedLabel,
    this.leadingIcon,
    this.highlighted = false,
    super.key,
  });
  final List<WenyouFilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String tooltip;
  final bool enabled;
  final WenyouDropdownFilterAppearance appearance;
  final String? optionKeyPrefix;
  final String? selectedLabel;
  final String? leadingIcon;
  final bool highlighted;

  /// 紧凑顶栏只显示一行。按最长中文选项预留宽度，切换选项时保持锚点位置。
  static double toolbarWidth(
    BuildContext context, {
    required int characters,
    bool leading = false,
  }) {
    final tokens = context.wenyouTokens;
    final caption = Theme.of(context).textTheme.wenyouCaption;
    final em = MediaQuery.textScalerOf(context).scale(caption.fontSize!);
    final iconWidth = tokens.space16 + tokens.space4;
    return tokens.space4 * 2 + em * characters + iconWidth * (leading ? 2 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final toolbar = appearance == WenyouDropdownFilterAppearance.toolbar;
    final quiet = appearance != WenyouDropdownFilterAppearance.outlined;
    // 大字优先保留筛选名称，隐藏辅助图标时仍保留展开反馈。
    final showLeading =
        leadingIcon != null && MediaQuery.textScalerOf(context).scale(12) <= 18;
    final label =
        selectedLabel ??
        options
            .where((option) => option.value == selected)
            .firstOrNull
            ?.label ??
        '';
    return WenyouSelectionMenu<T>(
      options: options,
      selected: selected,
      onSelected: onSelected,
      tooltip: tooltip,
      enabled: enabled,
      optionKeyPrefix: optionKeyPrefix,
      matchAnchorWidth: !quiet,
      anchorBuilder: (context, isOpen) => Container(
        constraints: BoxConstraints(
          minWidth: tokens.minimumTouchTarget,
          minHeight: tokens.minimumTouchTarget,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: toolbar
              ? tokens.space4
              : quiet
              ? tokens.space8
              : tokens.space12,
        ),
        decoration: BoxDecoration(
          color: isOpen
              ? tokens.accentedBackground
              : quiet
              ? null
              : tokens.panel,
          border: quiet
              ? null
              : Border.all(color: isOpen ? tokens.focus : tokens.input),
          borderRadius: BorderRadius.circular(tokens.radiusPanel),
        ),
        child: Row(
          mainAxisSize: quiet ? MainAxisSize.min : MainAxisSize.max,
          children: [
            if (showLeading) ...[
              WenyouIcon(
                leadingIcon!,
                size: 16,
                color: isOpen || highlighted
                    ? tokens.brandForeground
                    : tokens.mutedText,
              ),
              SizedBox(width: tokens.space4),
            ],
            Flexible(
              fit: quiet ? FlexFit.loose : FlexFit.tight,
              child: Text(
                label,
                maxLines: quiet ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style:
                    (quiet
                            ? Theme.of(context).textTheme.wenyouCaption
                            : Theme.of(context).textTheme.wenyouCompactBody)
                        .copyWith(
                          color: !enabled
                              ? tokens.mutedText
                              : isOpen
                              ? tokens.onAccentedBackground
                              : highlighted
                              ? tokens.brandForeground
                              : quiet
                              ? tokens.mutedText
                              : tokens.text,
                          fontWeight: highlighted
                              ? FontWeight.w600
                              : quiet
                              ? FontWeight.w500
                              : FontWeight.w400,
                        ),
              ),
            ),
            SizedBox(
              width: toolbar || showLeading ? tokens.space4 : tokens.space8,
            ),
            if (toolbar || leadingIcon != null)
              _FilterChevron(isOpen: isOpen)
            else
              WenyouIcon(
                isOpen
                    ? WenyouIconIds.navigationCollapse
                    : WenyouIconIds.navigationExpand,
                size: 16,
                color: tokens.mutedText,
              ),
          ],
        ),
      ),
    );
  }
}
