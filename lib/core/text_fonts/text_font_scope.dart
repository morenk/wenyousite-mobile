import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_read_ahead_policy.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_runtime.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_service.dart';

/// 文字随整篇正文排版。共用绘制层，也给滚动检查提供整篇的粗略范围。
/// 不能用任意 RepaintBoundary 代替，其他场景的子组件可能溢出边界。
class TextFontBodyBoundary extends RepaintBoundary {
  const TextFontBodyBoundary({required super.child, super.key});
}

/// 仅指定正文片段参与动态字体加载，UI 字体仍由应用主题决定。
class TextFontScope extends ConsumerStatefulWidget {
  const TextFontScope({
    required this.texts,
    required this.builder,
    this.readAhead = false,
    super.key,
  });
  final Map<String, String> texts;
  final bool readAhead;
  final Widget Function(BuildContext, TextFontRuntime?) builder;
  @override
  ConsumerState<TextFontScope> createState() => _TextFontScopeState();
}

class _TextFontScopeState extends ConsumerState<TextFontScope> {
  TextFontRuntime? _runtime;
  TextFontRuntime? _listening;
  TextFontService? _service;
  final _scrolls = <_FontScroll>{};
  RenderBox? _body;
  ScrollPosition? _deferredBy;
  Rect _screen = Rect.zero;
  List<(String, String)> _rendered = const [];
  bool _active = false;
  bool _ahead = false;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _screen =
        TickerMode.valuesOf(context).enabled &&
            ModalRoute.isCurrentOf(context) != false
        ? Offset.zero & MediaQuery.sizeOf(context)
        : Rect.zero;
    _watchScrolls();
    _service = ref.read(textFontServiceProvider);
    _runtime ??= _service?.currentRuntime;
    _scheduleVisibility();
  }

  void _watchScrolls() {
    _stopWaiting();
    for (final scroll in _scrolls) {
      scroll.detach(this);
    }
    _scrolls.clear();
    _body = null;
    if (widget.texts.isEmpty) return;
    context.visitAncestorElements((element) {
      if (_scrolls.isEmpty &&
          element is RenderObjectElement &&
          element.widget is TextFontBodyBoundary) {
        _body ??= element.renderObject as RenderBox;
      }
      if (element is StatefulElement && element.state is ScrollableState) {
        _scrolls.add(
          _FontScroll.of((element.state as ScrollableState).position),
        );
      }
      return true;
    });
    for (final scroll in _scrolls) {
      scroll.attach(this);
    }
  }

  @override
  void didUpdateWidget(covariant TextFontScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.texts.isEmpty != widget.texts.isEmpty) _watchScrolls();
    if (!mapEquals(oldWidget.texts, widget.texts)) {
      if (widget.texts.isEmpty) {
        _leave();
      } else if (_active) {
        unawaited(_load(ahead: _ahead));
      }
    }
    _scheduleVisibility();
  }

  void _scheduleVisibility() {
    if (widget.texts.isEmpty) return;
    _FontFrame.schedule(this);
    if (widget.readAhead) _scrolls.firstOrNull?.schedule();
  }

  // 只延后新进入的需求。正在显示的段落不因加速丢失样式或取消传输。
  bool _deferLoading() {
    for (final group in _scrolls) {
      final scroll = group.position;
      if (group.jumped &&
          widget.readAhead &&
          _service?.dynamicEnabled == true) {
        // 阅读滑块逐帧 jumpTo，不一定进入 Flutter 的滚动动画状态。
        // 只延迟一次布局确认，持续跳转期间不会下载途经的楼层。
        group.schedule();
        WidgetsBinding.instance.ensureVisualUpdate();
        return true;
      }
      if (scroll.isScrollingNotifier.value &&
          scroll.recommendDeferredLoading(context)) {
        if (_deferredBy != scroll) {
          _stopWaiting();
          _deferredBy = scroll;
          scroll.isScrollingNotifier.addListener(_scrollEnded);
        }
        return true;
      }
    }
    _stopWaiting();
    return false;
  }

  void _stopWaiting() {
    _deferredBy?.isScrollingNotifier.removeListener(_scrollEnded);
    _deferredBy = null;
  }

  void _scrollEnded() {
    _stopWaiting();
    _scheduleVisibility();
    // 最后一帧可能只改变滚动状态，没有新的像素位移。
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _listen(TextFontRuntime? runtime) {
    if (_listening == runtime) return;
    _listening?.removeListener(_changed);
    _listening = runtime;
    runtime?.addListener(_changed);
  }

  void _leave() {
    if (!_active) return;
    _active = false;
    _generation++;
    _listen(null);
    _service?.release(this);
    _runtime?.release(this);
  }

  Future<void> _load({required bool ahead}) async {
    _active = true;
    _ahead = ahead;
    final generation = ++_generation;
    final service = _service!;
    final starting = service.currentRuntime == null
        ? service.runtimeCreated
        : null;
    void connect() {
      if (mounted && _active && generation == _generation) {
        _listen(service.currentRuntime ?? _runtime);
        _changed();
      }
    }

    // 冷启动可以逐款注册，不等待同屏所有版本的元数据全部完成。
    starting?.addListener(connect);
    try {
      final pending = service.retain(this, widget.texts, ahead: ahead);
      connect();
      final runtime = await pending;
      if (!mounted || !_active || generation != _generation) return;
      runtime.setDemand(this, widget.texts, ahead: ahead);
      _listen(runtime);
      if (_runtime != runtime) {
        _redraw(runtime);
      } else {
        _changed();
      }
    } on Object {
      // 平台目录不可用时同样只回退正文，不阻断编辑。
    } finally {
      starting?.removeListener(connect);
    }
  }

  void _changed() {
    if (mounted && _active) _showCached(_listening);
  }

  void _showCached(TextFontRuntime? runtime) {
    if (runtime == null) return;
    if (!listEquals(_rendered, runtime.renderedShards(this, widget.texts))) {
      _redraw(runtime);
    }
  }

  void _redraw(TextFontRuntime runtime) {
    setState(() => _runtime = runtime);
    // 字形切换可以改变整段换行。即使滚动位置未变，也要接入新露出的邻段。
    for (final scroll in _scrolls) {
      scroll.schedule();
    }
  }

  @override
  void dispose() {
    _FontFrame.remove(this);
    _stopWaiting();
    _leave();
    for (final scroll in _scrolls) {
      scroll.detach(this);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appCapabilitiesProvider, (_, _) {
      _service = ref.read(textFontServiceProvider);
      if (_active && !_ahead) unawaited(_load(ahead: false));
      _scheduleVisibility();
    });
    _rendered = _runtime?.renderedShards(this, widget.texts) ?? const [];
    return widget.builder(context, _runtime);
  }
}

/// 同一滚动容器只挂一个位置监听，最后一段销毁即解绑。
class _FontScroll {
  _FontScroll(this.position);
  static final _groups = Expando<_FontScroll>();
  static _FontScroll of(ScrollPosition position) =>
      _groups[position] ??= _FontScroll(position);

  final ScrollPosition position;
  final scopes = <_TextFontScopeState>{};
  double? _last;
  bool towardBottom = true;
  bool jumped = false;

  void attach(_TextFontScopeState scope) {
    if (scopes.isEmpty) {
      _last = position.hasPixels ? position.pixels : null;
      towardBottom = position.axisDirection != AxisDirection.up;
      position.addListener(schedule);
    }
    scopes.add(scope);
  }

  void detach(_TextFontScopeState scope) {
    scopes.remove(scope);
    if (scopes.isEmpty) position.removeListener(schedule);
  }

  void schedule() => _FontFrame.next._scrolled.add(this);

  void beginFrame() {
    jumped = false;
    if (position.hasPixels) {
      final delta = position.pixels - (_last ?? position.pixels);
      if (delta.abs() >= 1) {
        towardBottom =
            (delta > 0) == (position.axisDirection == AxisDirection.down);
      }
      jumped =
          !position.isScrollingNotifier.value &&
          position.hasViewportDimension &&
          position.viewportDimension > 0 &&
          delta.abs() >
              position.viewportDimension * TextFontReadAheadPolicy.jumpScreens;
      _last = position.pixels;
    }
  }
}

/// 同一帧先订阅新进入的段落，再释放离屏段落。滚动经过相同分片时，
/// 不会因为回调顺序短暂清空服务、取消传输并重新启动元数据请求。
class _FontFrame {
  static _FontFrame? _scheduled;
  static _FontFrame get next => _scheduled ??= _FontFrame();
  _FontFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = null;
      _flush();
    });
  }

  static void schedule(_TextFontScopeState scope) => next._pending.add(scope);
  static void remove(_TextFontScopeState scope) =>
      _scheduled?._pending.remove(scope);

  final _pending = <_TextFontScopeState>{};
  final _scrolled = <_FontScroll>{};
  final _clips = <RenderAbstractViewport, Rect>{};
  final _transforms = <RenderObject, Matrix4>{};
  final _bodies = <RenderBox, Rect>{};

  void _flush() {
    for (final scroll in _scrolled) {
      if (scroll.scopes.isEmpty) continue;
      scroll.beginFrame();
      _pending.addAll(scroll.scopes);
    }
    final leaving = <_TextFontScopeState>{};
    final nearby = <_FontScroll, List<(double, _TextFontScopeState)>>{};
    for (final scope in _pending) {
      if (!scope.mounted || scope.widget.texts.isEmpty) continue;
      final distance = _distance(scope);
      if (distance == null || distance >= 0) {
        scope._stopWaiting();
        if (scope._active) leaving.add(scope);
        if (distance != null) {
          (nearby[scope._scrolls.first] ??= []).add((distance, scope));
        }
        continue;
      }
      if (scope._active && !scope._ahead) continue;
      if (scope._deferLoading()) {
        // 快速滚动不启动传输，仍同步离屏期间的撤回或已注册字形。
        scope._showCached(scope._service?.currentRuntime ?? scope._runtime);
      } else {
        unawaited(scope._load(ahead: false));
      }
    }
    for (final candidates in nearby.values) {
      candidates.sort((a, b) => a.$1.compareTo(b.$1));
      for (final (_, scope) in candidates.take(
        TextFontReadAheadPolicy.maximumParagraphs,
      )) {
        if (scope._deferLoading()) continue;
        leaving.remove(scope);
        if (!scope._active || !scope._ahead) {
          unawaited(scope._load(ahead: true));
        }
      }
    }
    for (final scope in leaving) {
      scope._leave();
    }
  }

  /// 可见段落优先。动态正文沿阅读方向提前一屏半，反向保留半屏；
  /// 只评估已经排版的文字，不扩大列表缓存或为未打开的内容创建组件。
  double? _distance(_TextFontScopeState scope) {
    if (scope._screen.isEmpty) return null;
    // 一篇含多段文字。整篇远离屏幕时只计算一次位置，进入附近范围
    // 再分别检查段落。边界和变换都仅在本帧内共享。
    final margin =
        scope._screen.height * TextFontReadAheadPolicy.forwardScreens;
    final body = scope._body;
    if (body != null && body.attached && body.hasSize) {
      final area = _bodies.putIfAbsent(
        body,
        () => MatrixUtils.transformRect(
          _transforms[body] ??= _toScreen(body),
          body.paintBounds,
        ),
      );
      if (area.top >= scope._screen.bottom + margin ||
          area.bottom <= scope._screen.top - margin) {
        return null;
      }
    }
    final box = scope.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final bounds = MatrixUtils.transformRect(
      _toScreen(box),
      Offset.zero & box.size,
    );
    if (bounds.isEmpty || !bounds.isFinite) return null;
    if (bounds.top >= scope._screen.bottom + margin ||
        bounds.bottom <= scope._screen.top - margin) {
      return null;
    }
    final viewport = RenderAbstractViewport.maybeOf(box.parent);
    final view = viewport == null
        ? scope._screen
        : _clip(viewport).intersect(scope._screen);
    if (view.isEmpty ||
        bounds.right <= view.left ||
        bounds.left >= view.right) {
      return null;
    }
    if (bounds.overlaps(view)) return -1;
    final scroll = scope._scrolls.firstOrNull;
    if (!scope.widget.readAhead ||
        scope._service?.dynamicEnabled != true ||
        scroll == null ||
        scroll.position.axis != Axis.vertical) {
      return null;
    }
    final below = bounds.top >= view.bottom;
    final distance =
        (below ? bounds.top - view.bottom : view.top - bounds.bottom) /
        view.height;
    return TextFontReadAheadPolicy.rank(
      distance,
      forward: below == scroll.towardBottom,
    );
  }

  // 长正文的段落共享布局祖先。按 Flutter 的绘制顺序逐层组合，
  // 每帧只向根节点求一次视口变换，不跨帧保留位置和缩放信息。
  Matrix4 _toScreen(RenderObject box) {
    final parent = box.parent;
    if (parent == null ||
        parent.parent == null ||
        box is RenderAbstractViewport) {
      return box.getTransformTo(null);
    }
    final matrix = Matrix4.copy(_transforms[parent] ??= _toScreen(parent));
    parent.applyPaintTransform(box, matrix);
    return matrix;
  }

  // 只在这一帧共享视口的全局裁剪范围，嵌套滚动和缩放后重新计算。
  Rect _clip(RenderAbstractViewport viewport) =>
      _clips.putIfAbsent(viewport, () {
        final bounds = MatrixUtils.transformRect(
          _transforms[viewport] ??= viewport.getTransformTo(null),
          viewport.paintBounds,
        );
        final outer = RenderAbstractViewport.maybeOf(viewport.parent);
        return outer == null ? bounds : bounds.intersect(_clip(outer));
      });
}
