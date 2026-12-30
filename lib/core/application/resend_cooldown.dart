import 'dart:async';

/// 只负责倒计时，不发送验证码、不改变投递结果或重试策略。
class ResendCooldown {
  ResendCooldown({required this.isActive, required this.onTick});

  final bool Function() isActive;
  final void Function(int remaining) onTick;
  Timer? _timer;

  void start(int seconds) {
    cancel();
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isActive()) {
        cancel();
        return;
      }
      // 应用回到前台时周期回调可能合并，按已过去的周期计算。
      final remaining = (seconds - timer.tick).clamp(0, seconds);
      if (remaining == 0) cancel();
      onTick(remaining);
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }
}
