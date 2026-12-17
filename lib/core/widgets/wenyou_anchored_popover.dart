import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';

enum WenyouPopoverPlacement { above, below }

enum WenyouPopoverAlignment { start, center, end }

enum WenyouPopoverActionTone { normal, destructive }

class WenyouPopoverHandle {
  const WenyouPopoverHandle({
    required this.isOpen,
    required this.open,
    required this.close,
    required this.toggle,
  });

  final bool isOpen;
  final VoidCallback open;
  final VoidCallback close;
  final VoidCallback toggle;
}

typedef WenyouPopoverAnchorBuilder =
    Widget Function(BuildContext context, WenyouPopoverHandle handle);
typedef WenyouPopoverBuilder =
    Widget Function(BuildContext context, VoidCallback close);

/// A route-local popup that follows its trigger without changing page layout
/// or taking focus away from an active composer.
class WenyouAnchoredPopover extends StatefulWidget {
  const WenyouAnchoredPopover({
    Size? size,
    Size Function()? measure,
    required this.anchorBuilder,
    required this.popoverBuilder,
    this.placement = WenyouPopoverPlacement.above,
    this.alignment = WenyouPopoverAlignment.center,
    this.gap = 8,
    this.semanticLabel = '弹出菜单',
    super.key,
  }) : assert((size == null) != (measure == null)),
       _size = size,
       _measure = measure;

  final Size? _size;
  final Size Function()? _measure;
  Size get size => _size ?? _measure!();
  final WenyouPopoverAnchorBuilder anchorBuilder;
  final WenyouPopoverBuilder popoverBuilder;
  final WenyouPopoverPlacement placement;
  final WenyouPopoverAlignment alignment;
  final double gap;
  final String semanticLabel;

  @override
  State<WenyouAnchoredPopover> createState() => _WenyouAnchoredPopoverState();
}

class _WenyouAnchoredPopoverState extends State<WenyouAnchoredPopover> {
  final MenuController _menuController = MenuController();
  final GlobalKey _anchorKey = GlobalKey();
  LocalHistoryEntry? _historyEntry;
  bool _isOpen = false;

  @override
  void dispose() {
    final entry = _historyEntry;
    _historyEntry = null;
    entry?.remove();
    if (_menuController.isOpen) _menuController.close();
    super.dispose();
  }

  void _open() {
    if (_menuController.isOpen) return;
    final size = widget.size;
    final renderObject = _anchorKey.currentContext?.findRenderObject();
    final anchorSize = renderObject is RenderBox
        ? renderObject.size
        : Size.zero;
    final x = switch (widget.alignment) {
      WenyouPopoverAlignment.start => 0.0,
      WenyouPopoverAlignment.center => (anchorSize.width - size.width) / 2,
      WenyouPopoverAlignment.end => anchorSize.width - size.width,
    };
    final y = switch (widget.placement) {
      WenyouPopoverPlacement.above => -size.height - widget.gap,
      WenyouPopoverPlacement.below => anchorSize.height + widget.gap,
    };
    _menuController.open(position: Offset(x, y));
  }

  void _close() {
    if (_menuController.isOpen) _menuController.close();
  }

  void _toggle() => _menuController.isOpen ? _close() : _open();

  void _onOpen() {
    if (!_isOpen) setState(() => _isOpen = true);
    final route = ModalRoute.of(context);
    if (route == null || _historyEntry != null) return;
    final entry = LocalHistoryEntry(
      onRemove: () {
        _historyEntry = null;
        _close();
      },
    );
    _historyEntry = entry;
    route.addLocalHistoryEntry(entry);
  }

  void _onClose() {
    if (_isOpen && mounted) setState(() => _isOpen = false);
    final entry = _historyEntry;
    _historyEntry = null;
    entry?.remove();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    // 私聊列表的每条消息都可能有操作菜单。只在展开时测量和构建菜单内容。
    final size = _isOpen ? widget.size : null;
    final handle = WenyouPopoverHandle(
      isOpen: _isOpen,
      open: _open,
      close: _close,
      toggle: _toggle,
    );
    return MenuAnchor(
      controller: _menuController,
      useRootOverlay: true,
      animated: false,
      consumeOutsideTap: true,
      crossAxisUnconstrained: false,
      reservedPadding: EdgeInsets.all(tokens.space8),
      onOpen: _onOpen,
      onClose: _onClose,
      style: MenuStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        fixedSize: WidgetStatePropertyAll(size),
        maximumSize: WidgetStatePropertyAll(size),
        backgroundColor: WidgetStatePropertyAll(tokens.panel),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(
          Theme.of(context).colorScheme.shadow.withValues(alpha: 0.16),
        ),
        elevation: WidgetStatePropertyAll(
          WenyouOverlayContract.elevation['popup'],
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.radiusPanel),
            side: BorderSide(color: tokens.border),
          ),
        ),
      ),
      menuChildren: [
        if (size != null)
          SizedBox(
            width: size.width,
            // MenuAnchor 内置纵向滚动。可变菜单让内容自然增高，固定面板维持原约束。
            height: widget._size?.height,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: widget.semanticLabel,
              child: _PopoverContents(
                placement: widget.placement,
                alignment: widget.alignment,
                child: widget.popoverBuilder(context, _close),
              ),
            ),
          )
        else
          const SizedBox.shrink(),
      ],
      builder: (context, _, _) => KeyedSubtree(
        key: _anchorKey,
        child: widget.anchorBuilder(context, handle),
      ),
    );
  }
}

/// MenuAnchor 继续管理焦点、外部点击和即时关闭。面板本身一次定位，
/// 选项从靠近触发器的一侧显现，避免重新测量或推迟第一帧的点击。
class _PopoverContents extends StatelessWidget {
  const _PopoverContents({
    required this.placement,
    required this.alignment,
    required this.child,
  });

  final WenyouPopoverPlacement placement;
  final WenyouPopoverAlignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pivot = AlignmentDirectional(switch (alignment) {
      WenyouPopoverAlignment.start => -1,
      WenyouPopoverAlignment.center => 0,
      WenyouPopoverAlignment.end => 1,
    }, placement == WenyouPopoverPlacement.above ? 1 : -1);
    return TweenAnimationBuilder<double>(
      duration: wenyouMotionDuration(context, WenyouFoundationMotion.fast),
      curve: wenyouStandardMotionCurve,
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (context, t, child) => Transform.scale(
        alignment: pivot,
        scale: .96 + .04 * t,
        transformHitTests: false,
        child: Opacity(opacity: .32 + .68 * t, child: child),
      ),
    );
  }
}

@immutable
class WenyouPopoverAction<T> {
  const WenyouPopoverAction({
    required this.value,
    required this.icon,
    required this.label,
    this.semanticsLabel,
    this.enabled = true,
    this.loading = false,
    this.tone = WenyouPopoverActionTone.normal,
    this.key,
  });

  final T value;
  final String icon;
  final String label;
  final String? semanticsLabel;
  final bool enabled;
  final bool loading;
  final WenyouPopoverActionTone tone;
  final Key? key;
}

class WenyouAnchoredActionBubble<T> extends StatelessWidget {
  const WenyouAnchoredActionBubble({
    required this.actions,
    required this.anchorBuilder,
    required this.onSelected,
    this.placement = WenyouPopoverPlacement.above,
    this.alignment = WenyouPopoverAlignment.center,
    this.semanticLabel = '操作菜单',
    super.key,
  });

  static const double actionWidth = 56;
  static const double actionHeight = 72;
  static const double panelPadding = 8;
  static const int maxActionsPerRow = 5;
  static const double _iconSize = 22;

  final List<WenyouPopoverAction<T>> actions;
  final WenyouPopoverAnchorBuilder anchorBuilder;
  final ValueChanged<T> onSelected;
  final WenyouPopoverPlacement placement;
  final WenyouPopoverAlignment alignment;
  final String semanticLabel;

  // SafeArea 和 Scaffold 会移除子树已经避让的边距，菜单使用根浮层的可用空间。
  Size _viewport(BuildContext context) {
    final window = MediaQuery.of(
      Navigator.of(context, rootNavigator: true).context,
    );
    final edges =
        window.padding +
        window.viewInsets +
        EdgeInsets.all(context.wenyouTokens.space8);
    return edges.deflateSize(window.size);
  }

  ({Size panel, List<Size> cells}) _measure(
    BuildContext context,
    TextStyle style,
    MediaQueryData media,
  ) {
    final tokens = context.wenyouTokens;
    final width = math.max(1.0, _viewport(context).width - 2 * panelPadding);
    final fontSize = style.fontSize!;
    final scaled = media.textScaler.scale(fontSize);
    final glyph = scaled + (style.letterSpacing ?? 0);
    final inset = 2 * tokens.space4;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: media.textScaler,
      locale: Localizations.maybeLocaleOf(context),
    );
    // 常规字号保持原有网格。放大后若一行足够宽，给长标签留足空间。
    final expanded = scaled > fontSize;
    final widths = List.filled(actions.length, actionWidth);
    if (expanded) {
      for (final (i, action) in actions.indexed) {
        painter.text = TextSpan(text: action.label, style: style);
        painter.layout();
        widths[i] = math.max(
          actionWidth,
          painter.width.ceilToDouble() + 2 * tokens.space8,
        );
      }
    }
    final singleRow =
        expanded &&
        actions.length <= maxActionsPerRow &&
        widths.reduce((a, b) => a + b) <= width;
    // 一行放不下时，按三个汉字估算列数，空余宽度最多再留给每项一个字。
    final widest = widths.reduce(math.max);
    double cellWidth(int characters) => (characters * glyph + 2 * tokens.space8)
        .ceilToDouble()
        .clamp(actionWidth, widest);
    var columns = singleRow
        ? actions.length
        : math.min(
            math.min(actions.length, maxActionsPerRow),
            math.max(1, width ~/ cellWidth(3)),
          );
    final rows = (actions.length / columns).ceil();
    if (expanded) columns = (actions.length / rows).ceil();
    if (!singleRow) {
      widths.fillRange(
        0,
        actions.length,
        math.min(cellWidth(4), (width / columns).floorToDouble()),
      );
    }
    final heights = List.filled(rows, actionHeight);
    for (var i = 0; i < actions.length; i++) {
      painter.text = TextSpan(text: actions[i].label, style: style);
      painter.layout(maxWidth: math.max(1, widths[i] - inset));
      final row = i ~/ columns;
      heights[row] = math.max(
        heights[row],
        painter.height.ceilToDouble() +
            _iconSize +
            tokens.space4 +
            2 * tokens.space8,
      );
    }
    painter.dispose();
    return (
      panel: Size(
        widths.take(columns).reduce((a, b) => a + b) + 2 * panelPadding,
        heights.reduce((a, b) => a + b) + 2 * panelPadding,
      ),
      cells: [
        for (var i = 0; i < actions.length; i++)
          Size(widths[i], heights[i ~/ columns]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(actions.isNotEmpty);
    final media = MediaQuery.of(context);
    final caption = Theme.of(context).textTheme.wenyouCaption;
    final expanded =
        media.textScaler.scale(caption.fontSize!) > caption.fontSize!;
    final style = caption.copyWith(height: expanded ? 1.15 : 1.05);
    late final layout = _measure(context, style, media);
    return WenyouAnchoredPopover(
      measure: () {
        // 重开时键盘高度可能已经变化。
        final height = _viewport(context).height;
        return Size(
          layout.panel.width,
          math.min(layout.panel.height, math.max(1, height)),
        );
      },
      placement: placement,
      alignment: alignment,
      semanticLabel: semanticLabel,
      anchorBuilder: anchorBuilder,
      popoverBuilder: (context, close) => Padding(
        padding: const EdgeInsets.all(panelPadding),
        child: Wrap(
          children: [
            for (final (index, action) in actions.indexed)
              _WenyouPopoverActionButton<T>(
                action: action,
                cell: layout.cells[index],
                style: style,
                onPressed: () {
                  close();
                  onSelected(action.value);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _WenyouPopoverActionButton<T> extends StatelessWidget {
  const _WenyouPopoverActionButton({
    required this.action,
    required this.cell,
    required this.style,
    required this.onPressed,
  });

  final WenyouPopoverAction<T> action;
  final Size cell;
  final TextStyle style;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final destructive = action.tone == WenyouPopoverActionTone.destructive;
    final color = destructive
        ? Theme.of(context).colorScheme.error
        : tokens.text;
    return ConstrainedBox(
      constraints: BoxConstraints.tightFor(
        width: cell.width,
      ).copyWith(minHeight: cell.height),
      child: Semantics(
        key: action.key,
        container: true,
        button: true,
        enabled: action.enabled && !action.loading,
        label: action.semanticsLabel ?? action.label,
        child: InkWell(
          onTap: action.enabled && !action.loading ? onPressed : null,
          borderRadius: BorderRadius.circular(tokens.radiusControl),
          child: ExcludeSemantics(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.space4,
                vertical: tokens.space8,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment:
                    cell.height > WenyouAnchoredActionBubble.actionHeight
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  if (action.loading)
                    SizedBox.square(
                      dimension: WenyouAnchoredActionBubble._iconSize,
                      child: WenyouCircularProgressIndicator(
                        strokeWidth: 2,
                        color: tokens.brandForeground,
                      ),
                    )
                  else
                    WenyouIcon(
                      action.icon,
                      size: WenyouAnchoredActionBubble._iconSize,
                      color: action.enabled ? color : tokens.mutedText,
                    ),
                  SizedBox(height: tokens.space4),
                  Text(
                    action.label,
                    textAlign: TextAlign.center,
                    style: style.copyWith(
                      color: action.enabled ? color : tokens.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
