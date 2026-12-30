import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_visibility.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_search_match.dart';

/// 仅绑定本次推入的详情页。楼层、楼中楼和子贴正文均有稳定帖子 ID。
class ReadingSearchTarget implements WenyouCardNavigation {
  ReadingSearchTarget({
    required this.postId,
    required this.query,
    required this.origin,
  });
  final String postId;
  final String query;
  @override
  final WenyouCardOrigin? origin;
  bool _handled = false;
  bool _closed = false;
  int _index = 0;
  final _panel =
      ValueNotifier<({int index, int total, _ReadingHighlightState owner})?>(
        null,
      );

  @override
  Widget wrap(Widget child) => _ReadingTargetScope(
    target: this,
    child: Listener(
      onPointerDown: (_) => _handled = true,
      onPointerSignal: (_) => _handled = true,
      child: child,
    ),
  );

  static Widget decorate(
    BuildContext context, {
    required String postId,
    required Widget child,
  }) {
    final target = context
        .dependOnInheritedWidgetOfExactType<_ReadingTargetScope>()
        ?.target;
    if (target == null ||
        target.postId != postId ||
        target.query.trim().isEmpty) {
      return child;
    }
    return _ReadingHighlight(target: target, child: child);
  }
}

class _ReadingTargetScope extends InheritedWidget {
  const _ReadingTargetScope({required this.target, required super.child});
  final ReadingSearchTarget target;
  @override
  bool updateShouldNotify(_ReadingTargetScope oldWidget) =>
      target != oldWidget.target;
}

class _ReadingHighlight extends StatefulWidget {
  const _ReadingHighlight({required this.target, required this.child});
  final ReadingSearchTarget target;
  final Widget child;
  @override
  State<_ReadingHighlight> createState() => _ReadingHighlightState();
}

/// 由阅读页承载，与单个 Markdown 的选区、滚动和语义树分离。
class ReadingSearchControls extends StatelessWidget {
  const ReadingSearchControls({super.key});

  @override
  Widget build(BuildContext context) {
    final target = context
        .dependOnInheritedWidgetOfExactType<_ReadingTargetScope>()
        ?.target;
    if (target == null) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: target._panel,
      builder: (context, panel, _) {
        if (panel == null || !panel.owner.mounted) {
          return const SizedBox.shrink();
        }
        final tokens = context.wenyouTokens;
        return Material(
          color: tokens.softPanel,
          child: Padding(
            padding: EdgeInsets.only(left: tokens.space12),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    label: '第 ${panel.index + 1} 处，共 ${panel.total} 处',
                    liveRegion: true,
                    excludeSemantics: true,
                    child: Text(
                      '${panel.index + 1} / ${panel.total}',
                      style: Theme.of(context).textTheme.wenyouCompactTitle,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ),
                if (panel.total > 1) ...[
                  IconButton(
                    tooltip: '上一处',
                    icon: const WenyouIcon(WenyouIconIds.navigationCollapse),
                    onPressed: () => panel.owner.step(-1),
                  ),
                  IconButton(
                    tooltip: '下一处',
                    icon: const WenyouIcon(WenyouIconIds.navigationExpand),
                    onPressed: () => panel.owner.step(1),
                  ),
                ],
                IconButton(
                  tooltip: '关闭搜索高亮',
                  icon: const WenyouIcon(WenyouIconIds.actionClose),
                  onPressed: panel.owner.close,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ReadingHighlightState extends State<_ReadingHighlight> {
  bool _scheduled = false;
  bool _active = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _active =
        DiscussionTargetVisibility.maybeOf(context)?.visible != false &&
        ModalRoute.isCurrentOf(context) != false;
    _afterLayout();
  }

  void _afterLayout() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _update();
    });
  }

  void step(int direction) {
    if (mounted) _update(direction);
  }

  void close() {
    if (!mounted) return;
    widget.target._closed = true;
    widget.target._panel.value = null;
    setState(() {});
  }

  void _update([int direction = 0]) {
    final target = widget.target;
    final box = context.findRenderObject();
    if (box is! _MatchPaintBox || !box.attached || !box.hasSize) return;
    final total = box.matches.length;
    if (!_active || target._closed || total == 0) {
      if (target._panel.value?.owner == this) target._panel.value = null;
      return;
    }
    target._index = (target._index + direction) % total;
    box.select(target._index);
    target._panel.value = (index: target._index, total: total, owner: this);
    // 首次布局只校正一次；此后仅用户按上下切换才改变位置。
    if (direction == 0 && target._handled) return;
    target._handled = true;
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (position == null ||
        viewport == null ||
        !position.hasContentDimensions ||
        (direction == 0 && position.isScrollingNotifier.value)) {
      return;
    }
    final rect = box.matches[target._index].first;
    final focus = viewport.getOffsetToReveal(box, .4, rect: rect).offset;
    if (focus.isFinite &&
        (direction != 0 ||
            (position.pixels - focus).abs() >
                position.viewportDimension * .25)) {
      position.jumpTo(
        focus.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    }
  }

  @override
  void dispose() {
    final target = widget.target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (target._panel.value?.owner == this) target._panel.value = null;
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MatchOverlay(
    query: widget.target._closed ? null : widget.target.query,
    color: context.wenyouTokens.brandForeground,
    onLayout: _afterLayout,
    child: widget.child,
  );
}

class _MatchOverlay extends SingleChildRenderObjectWidget {
  const _MatchOverlay({
    required this.query,
    required this.color,
    required this.onLayout,
    required super.child,
  });
  final String? query;
  final Color color;
  final VoidCallback onLayout;
  @override
  _MatchPaintBox createRenderObject(BuildContext context) =>
      _MatchPaintBox()..update(query, color, onLayout);
  @override
  void updateRenderObject(BuildContext context, _MatchPaintBox renderObject) {
    renderObject.update(query, color, onLayout);
  }
}

/// 一个命中可能跨行或跨样式。按匹配范围分组，在布局后缓存，滚动绘制不再遍历全文。
class _MatchPaintBox extends RenderProxyBox {
  String? _query;
  late Color _color;
  late VoidCallback _onLayout;
  int _index = 0;
  final matches = <List<Rect>>[];

  void update(String? query, Color color, VoidCallback onLayout) {
    _onLayout = onLayout;
    _color = color;
    if (_query != query) {
      _query = query;
      markNeedsLayout();
    }
    markNeedsPaint();
  }

  void select(int index) {
    if (_index == index) return;
    _index = index;
    markNeedsPaint();
  }

  @override
  void performLayout() {
    super.performLayout();
    matches.clear();
    if (_query == null) return;
    final pattern = literalSearchPattern(_query!);
    void inspect(RenderObject node) {
      if (!node.attached) return;
      if (node is RenderParagraph && node.hasSize) {
        final text = node.text.toPlainText(includeSemanticsLabels: false);
        final transform = node.getTransformTo(this);
        for (final hit in pattern.allMatches(text)) {
          final range = TextSelection(
            baseOffset: hit.start,
            extentOffset: hit.end,
          );
          final rects = [
            for (final box in node.getBoxesForSelection(range))
              MatrixUtils.transformRect(transform, box.toRect()),
          ];
          if (rects.isNotEmpty) matches.add(rects);
        }
      }
      node.visitChildren(inspect);
    }

    visitChildren(inspect);
    _onLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paint = Paint();
    for (var i = 0; i < matches.length; i++) {
      paint.color = _color.withValues(alpha: i == _index ? .32 : .13);
      for (final rect in matches[i]) {
        context.canvas.drawRect(rect.shift(offset), paint);
      }
    }
    super.paint(context, offset);
  }
}
