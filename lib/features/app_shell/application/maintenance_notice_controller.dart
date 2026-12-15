import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/app_shell/application/startup_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/domain/contract_info.dart';

final maintenanceNoticeControllerProvider =
    NotifierProvider<MaintenanceNoticeController, MaintenanceNotice?>(
      MaintenanceNoticeController.new,
      dependencies: [metaRepositoryProvider, startupControllerProvider],
    );

class MaintenanceNoticeController extends Notifier<MaintenanceNotice?> {
  final _dismissed = <MaintenanceNotice>{};
  Timer? _expiry;
  int _revision = 0;
  bool _refreshing = false;

  @override
  MaintenanceNotice? build() {
    // 首次进入和恢复前台共用启动检查，不额外拉取一次 meta。
    final contract = ref.watch(
      startupControllerProvider.select((state) => state.contract),
    );
    ref.onDispose(() {
      ++_revision;
      _expiry?.cancel();
    });
    return _activeNotice(contract?.maintenanceNotice);
  }

  MaintenanceNotice? _activeNotice(MaintenanceNotice? notice) {
    ++_revision;
    _expiry?.cancel();
    final now = DateTime.now().toUtc();
    _dismissed.removeWhere((value) => !value.endsAt.isAfter(now));
    if (notice == null ||
        notice.title.isEmpty ||
        notice.content.isEmpty ||
        notice.startsAt.isAfter(now) ||
        !notice.endsAt.isAfter(now) ||
        _dismissed.contains(notice)) {
      return null;
    }
    _expiry = Timer(notice.endsAt.difference(now), () => state = null);
    return notice;
  }

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    final revision = _revision;
    try {
      final result = await ref.read(metaRepositoryProvider).fetch();
      // 回前台得到的新结果和手动关闭都优先于迟到的下拉刷新。
      if (revision == _revision) {
        state = _activeNotice(result.maintenanceNotice);
      }
    } on ApiFailure {
      // 公告刷新独立于首页加载。离线时保留未过期的公告及其定时器。
    } finally {
      _refreshing = false;
    }
  }

  void dismiss() {
    if (state case final notice?) _dismissed.add(notice);
    state = _activeNotice(null);
  }
}
