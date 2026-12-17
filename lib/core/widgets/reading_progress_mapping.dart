import 'package:flutter/widgets.dart';

/// 可见期间以滑块当前位置为基准。懒列表的总长是估算值，重新估算或
/// 补页只能改变剩余路程，不能把已经走过的距离按新比例重新播放。
class ReadingProgressMapping {
  double fraction = 0;
  bool _following = false;
  bool hasBefore = false;
  bool hasAfter = false;
  ({double min, double max, double pixels, double fraction})? _origin;
  double _lastPixels = 0;
  ({double pixels, double fraction})? _grab;

  void reset() {
    _following = false;
    _origin = null;
    _grab = null;
  }

  void synchronize(ScrollMetrics metrics, double max) {
    final min = metrics.minScrollExtent;
    if (max <= min || (!hasBefore && metrics.extentBefore <= .5)) {
      _origin = null;
      fraction = 0;
    } else if (!hasAfter && metrics.extentAfter <= .5) {
      // 最后一页为空或全是重复项时，游标已关闭但不会再有滚动增量。
      _origin = null;
      fraction = 1;
    } else if (!_following ||
        (fraction == 1 && metrics.extentAfter > 0) ||
        (fraction == 0 && metrics.extentBefore > 0)) {
      _origin = null;
      fraction = ((metrics.pixels - min) / (max - min)).clamp(0, 1);
    }
  }

  void start(ScrollMetrics metrics, {required bool visible}) {
    if (!visible) {
      reset();
      synchronize(metrics, metrics.maxScrollExtent);
    }
    _following = true;
  }

  void move(ScrollMetrics metrics, double delta) {
    if (!_following || delta == 0) return;
    // 尚有相邻页时多留一屏行程。仅在估算或坐标系变化时重新定基准，
    // 这样反复阅读同一段时始终沿原来的路径返回，不按每次转向重算。
    final min =
        metrics.minScrollExtent - (hasBefore ? metrics.viewportDimension : 0);
    final max =
        metrics.maxScrollExtent + (hasAfter ? metrics.viewportDimension : 0);
    final before = metrics.pixels - delta;
    var origin = _origin;
    if (origin == null ||
        origin.min != min ||
        origin.max != max ||
        (before - _lastPixels).abs() > .01) {
      origin = _origin = (
        min: min,
        max: max,
        pixels: before.clamp(min, max),
        fraction: fraction,
      );
    }
    _lastPixels = metrics.pixels;
    final offset = metrics.pixels.clamp(min, max) - origin.pixels;
    if (offset > 0) {
      fraction =
          origin.fraction +
          (1 - origin.fraction) * offset / (max - origin.pixels);
    } else if (offset < 0) {
      fraction =
          origin.fraction + origin.fraction * offset / (origin.pixels - min);
    } else {
      fraction = origin.fraction;
    }
    fraction = fraction.clamp(0, 1);
  }

  void grab(double pixels) {
    _origin = null;
    _grab = (pixels: pixels, fraction: fraction);
  }

  void releaseGrab() => _grab = null;

  /// 抓取点按实际像素固定，左右两段分别线性映射到首尾。
  double dragOffset(double min, double max) {
    final grab = _grab;
    if (grab == null) return min + (max - min) * fraction;
    final origin = grab.pixels.clamp(min, max);
    if (fraction == grab.fraction) return origin;
    if (fraction < grab.fraction) {
      return min + (origin - min) * fraction / grab.fraction;
    }
    return origin +
        (max - origin) * (fraction - grab.fraction) / (1 - grab.fraction);
  }
}
