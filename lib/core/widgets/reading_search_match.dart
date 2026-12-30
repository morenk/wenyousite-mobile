import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

class _ReadingHighlightState extends State<_ReadingHighlight> {
  Timer? _timer;
  RegExp? _pattern;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 等目标窗口已揭开再计时。用户先滚动、切换子贴或返回时不再追赶。
    if (DiscussionTargetVisibility.maybeOf(context)?.visible == false ||
        ModalRoute.isCurrentOf(context) == false ||
        widget.target._handled) {
      return;
    }
    final target = widget.target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          target != widget.target ||
          target._handled ||
          ModalRoute.isCurrentOf(context) == false ||
          DiscussionTargetVisibility.maybeOf(context)?.visible == false) {
        return;
      }
      target._handled = true;
      final box = context.findRenderObject();
      if (box is! _MatchPaintBox || !box.attached || !box.hasSize) return;
      final pattern = literalSearchPattern(target.query);
      final first = box.matches(pattern).firstOrNull;
      if (first == null) return;
      // 只有首个匹配远离当前可读区域时才校正一次，保留已有楼层定位。
      final position = Scrollable.maybeOf(
        context,
        axis: Axis.vertical,
      )?.position;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (position != null &&
          viewport != null &&
          position.hasContentDimensions &&
          !position.isScrollingNotifier.value) {
        final focus = viewport.getOffsetToReveal(box, .4, rect: first).offset;
        if (focus.isFinite &&
            (position.pixels - focus).abs() >
                position.viewportDimension * .25) {
          position.jumpTo(
            focus.clamp(position.minScrollExtent, position.maxScrollExtent),
          );
        }
      }
      setState(() => _pattern = pattern);
      _timer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _pattern = null);
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MatchOverlay(
    pattern: _pattern,
    color: context.wenyouTokens.brandForeground.withValues(alpha: .24),
    child: widget.child,
  );
}

class _MatchOverlay extends SingleChildRenderObjectWidget {
  const _MatchOverlay({
    required this.pattern,
    required this.color,
    required super.child,
  });
  final RegExp? pattern;
  final Color color;
  @override
  _MatchPaintBox createRenderObject(BuildContext context) => _MatchPaintBox();
  @override
  void updateRenderObject(BuildContext context, _MatchPaintBox renderObject) {
    renderObject.update(pattern, color);
  }
}

/// 从已排版的字形位置绘制底色，不拆分富文本、不占用选区，不修改语义树。
class _MatchPaintBox extends RenderProxyBox {
  RegExp? _pattern;
  Color? _color;
  void update(RegExp? pattern, Color color) {
    if (_pattern == pattern && _color == color) return;
    _pattern = pattern;
    _color = color;
    markNeedsPaint();
  }

  List<Rect> matches(RegExp pattern) {
    final rectangles = <Rect>[];
    void inspect(RenderObject node) {
      if (!node.attached) return;
      if (node is RenderParagraph && node.hasSize) {
        final text = node.text.toPlainText(includeSemanticsLabels: false);
        for (final hit in pattern.allMatches(text)) {
          final range = TextSelection(
            baseOffset: hit.start,
            extentOffset: hit.end,
          );
          for (final box in node.getBoxesForSelection(range)) {
            rectangles.add(
              MatrixUtils.transformRect(
                node.getTransformTo(this),
                box.toRect(),
              ),
            );
          }
        }
      }
      node.visitChildren(inspect);
    }

    visitChildren(inspect);
    return rectangles;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final pattern = _pattern;
    if (pattern != null) {
      final paint = Paint()..color = _color!;
      for (final rect in matches(pattern)) {
        context.canvas.drawRect(rect.shift(offset), paint);
      }
    }
    super.paint(context, offset);
  }
}
