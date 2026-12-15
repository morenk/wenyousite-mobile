import 'package:wenyousite_mobile/core/text_fonts/text_font_read_ahead_policy.dart';

/// 按单调时钟计算的滑动窗口。网络尝试失败也不退还流量预留；
/// 到期自然补充额度，不能因页面销毁重置窗口。
class TextFontDownloadWindow {
  TextFontDownloadWindow({
    required this.period,
    required this.maximumBytes,
    required this.maximumRequests,
  }) {
    if (period <= Duration.zero || maximumBytes <= 0 || maximumRequests <= 0) {
      throw ArgumentError('下载窗口必须为正数');
    }
  }
  final Duration period;
  int maximumBytes;
  int maximumRequests;
  void tighten({required int bytes, required int requests}) {
    if (bytes < 1 || requests < 1) throw ArgumentError('窗口上限必须为正数');
    if (bytes < maximumBytes) maximumBytes = bytes;
    if (requests < maximumRequests) maximumRequests = requests;
  }

  final _attempts = <({Duration at, int bytes, bool ahead})>[];
  Duration _lastObserved = Duration.zero;

  /// 返回最早可开始的单调时刻；调用方定时唤醒，不要求用户刷新。
  Duration availableAt(int bytes, Duration elapsed) {
    if (bytes <= 0 || bytes > maximumBytes) {
      throw RangeError.range(bytes, 1, maximumBytes, 'bytes');
    }
    // 时间输入倒退时不能提前释放额度。
    final now = elapsed < _lastObserved ? _lastObserved : elapsed;
    _lastObserved = now;
    _attempts.removeWhere((a) => now - a.at >= period);
    return _firstAdmission(bytes, now, _attempts);
  }

  Duration _firstAdmission(
    int bytes,
    Duration now,
    List<({Duration at, int bytes, bool ahead})> attempts, {
    int? byteLimit,
    int? requestLimit,
  }) {
    final allowedBytes = byteLimit ?? maximumBytes;
    final allowedRequests = requestLimit ?? maximumRequests;
    var usedBytes = attempts.fold(0, (sum, a) => sum + a.bytes);
    var usedRequests = attempts.length;
    if (usedBytes + bytes <= allowedBytes && usedRequests < allowedRequests) {
      return now;
    }
    for (final attempt in attempts) {
      usedBytes -= attempt.bytes;
      usedRequests--;
      if (usedBytes + bytes <= allowedBytes && usedRequests < allowedRequests) {
        return attempt.at + period;
      }
    }
    throw StateError('窗口记账不一致');
  }

  /// 同时检查总量和提前请求的份额，准确等到最早可用时刻。
  /// 单个对象超过预备上限时不设重试定时器，进入阅读区后按正常额度处理。
  Duration? readAheadAt(int bytes, Duration elapsed) {
    final extraBytes = TextFontReadAheadPolicy.networkLimit(maximumBytes);
    final extraRequests = TextFontReadAheadPolicy.networkLimit(maximumRequests);
    if (bytes > extraBytes || extraRequests == 0) return null;
    availableAt(bytes, elapsed);
    final shared = _firstAdmission(
      bytes,
      _lastObserved,
      _attempts,
      byteLimit: TextFontReadAheadPolicy.softLimit(maximumBytes),
      requestLimit: TextFontReadAheadPolicy.softLimit(maximumRequests),
    );
    final ahead = _firstAdmission(
      bytes,
      _lastObserved,
      _attempts.where((attempt) => attempt.ahead).toList(),
      byteLimit: extraBytes,
      requestLimit: extraRequests,
    );
    return shared > ahead ? shared : ahead;
  }

  bool reserve(
    int bytes,
    Duration elapsed, {
    int? reservedForEarlier,
    bool ahead = false,
  }) {
    final ready = ahead
        ? readAheadAt(bytes, elapsed)
        : availableAt(bytes, elapsed);
    if (ready == null || ready > elapsed) return false;
    if (reservedForEarlier != null) {
      final earlierReady = availableAt(reservedForEarlier, elapsed);
      // 后来的小资源可以使用余量，但不能推迟队首大资源的最早时刻。
      if (earlierReady <= elapsed ||
          _firstAdmission(reservedForEarlier, elapsed, [
                ..._attempts,
                (at: elapsed, bytes: bytes, ahead: ahead),
              ]) >
              earlierReady) {
        return false;
      }
    }
    _attempts.add((at: elapsed, bytes: bytes, ahead: ahead));
    return true;
  }
}
