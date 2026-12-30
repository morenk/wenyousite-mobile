import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/application/data_saver_preference.dart';
import 'package:wenyousite_mobile/features/posts/discussion.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_controller.dart';

/// 只在可见的当前页面低频读取，不与手动定位、后台页面或省流模式竞争。
class ThreadNewFloors extends ConsumerStatefulWidget {
  const ThreadNewFloors({
    required this.controller,
    required this.maxNumber,
    required this.onOpen,
    required this.canCheck,
    super.key,
  });
  final ThreadDetailController controller;
  final int maxNumber;
  final Future<void> Function(String) onOpen;
  final bool Function() canCheck;

  @override
  ConsumerState<ThreadNewFloors> createState() => _ThreadNewFloorsState();
}

class _ThreadNewFloorsState extends ConsumerState<ThreadNewFloors> {
  late final Timer _timer;
  ({String id, int number})? _target;
  int _dismissed = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _check());
  }

  bool get _active =>
      mounted &&
      widget.canCheck() &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      ModalRoute.isCurrentOf(context) == true &&
      !ref.read(dataSaverPreferenceControllerProvider).enabled;

  Future<void> _check() async {
    if (_busy || !_active) return;
    _busy = true;
    try {
      final target = await widget.controller.checkNewFloor();
      if (!_active ||
          target == null ||
          target.number <= _dismissed ||
          target.number <= widget.maxNumber) {
        return;
      }
      setState(() => _target = target);
    } finally {
      _busy = false;
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = _target;
    if (target == null || target.number <= widget.maxNumber) {
      return const SizedBox.shrink();
    }
    return DiscussionNotice(
      label: '有新楼层',
      closeLabel: '关闭新楼层提示',
      onClose: () => setState(() {
        _dismissed = target.number;
        _target = null;
      }),
      onPressed: () => widget.onOpen(target.id),
    );
  }
}
