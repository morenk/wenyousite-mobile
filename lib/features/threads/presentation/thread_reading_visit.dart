import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_controller.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_reading_history_ports.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';

/// 每次进入子贴只读取一次旧分界。新写入的位置留给下次进入，避免分界随滚动移动。
class ThreadReadingVisit {
  ThreadReadingVisit(this.history, this.reading, this.onChanged);

  final ThreadReadingHistory history;
  final ReadingQuickScrollController reading;
  final VoidCallback onChanged;
  ViewerScope? _viewer;
  ThreadReadingKey? _key;
  ThreadReadingPoint? _previous;
  ThreadReadingPoint? _saved;
  int? _previousBound;
  int? _confirmedBound;
  ThreadDetailState? _state;
  Timer? _idle;
  int _generation = 0;
  bool _loaded = false;
  bool _dismissed = false;
  bool _active = false;

  ThreadReadingPoint? get offer {
    final state = _state;
    final previous = _previous;
    if (_dismissed ||
        previous == null ||
        state == null ||
        state.window == null ||
        state.floorAuthorId != null ||
        state.isLoadingFloors ||
        state.maxNumber < previous.number ||
        (previous.number == 1 && previous.offset <= 0 && !state.hasMore)) {
      return null;
    }
    return previous;
  }

  String? get firstNewId {
    final state = _state;
    final old = _previousBound;
    if (state == null || old == null || state.floorAuthorId != null) {
      return null;
    }
    return firstNewFloor(state, old);
  }

  void synchronize({
    required ViewerScope viewer,
    required String threadId,
    required ThreadDetailState state,
    required bool explicitTarget,
    required bool active,
  }) {
    final user = viewer.session.accountId;
    final sub = state.selectedSubthreadId;
    final key = user == null || sub == null
        ? null
        : (accountId: user, threadId: threadId, subthreadId: sub);
    _state = state;
    _active = active;
    if (_viewer != viewer || key != _key) {
      _idle?.cancel();
      _viewer = viewer;
      _key = key;
      _previous = null;
      _saved = null;
      _previousBound = null;
      _confirmedBound = null;
      _dismissed = false;
      _loaded = false;
      final generation = ++_generation;
      if (key != null) {
        unawaited(
          history.read(key).then((record) {
            if (generation != _generation) return;
            _loaded = true;
            _previous = _saved = record?.point;
            _previousBound = record?.upperBound;
            if (record != null) onChanged();
            changed();
          }),
        );
      }
    }
    if (explicitTarget || state.floorAuthorId != null) _dismissed = true;
    if (!_active) _idle?.cancel();
    if (key == null &&
        user != null &&
        state.phase == ThreadDetailPhase.failed &&
        const {403, 404}.contains(state.failure?.httpStatus) &&
        _revoked != (viewer, threadId)) {
      _revoked = (viewer, threadId);
      unawaited(history.forgetThread(user, threadId));
    } else if (key != null) {
      _revoked = null;
    }
  }

  (ViewerScope, String)? _revoked;

  void dismiss() {
    if (_dismissed) return;
    final visible = offer != null;
    _dismissed = true;
    if (visible) onChanged();
    changed();
  }

  void removed(String postId) {
    final key = _key;
    if (key == null) return;
    if (_previous?.postId == postId) {
      _previous = null;
      onChanged();
    }
    if (_saved?.postId == postId) _saved = null;
    unawaited(history.forget(key, postId));
  }

  bool get _canSample =>
      _active &&
      _loaded &&
      offer == null &&
      _key != null &&
      _state?.window != null &&
      _state?.floorAuthorId == null &&
      _state?.isRefreshing == false &&
      _state?.isLoadingFloors == false &&
      reading.enabled &&
      !reading.isDragging &&
      reading.canScroll &&
      !reading.scrollController.position.isScrollingNotifier.value &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void changed() {
    _idle?.cancel();
    final state = _state;
    // 访问与滚动独立。即使不足一屏、没有进度或未点击继续阅读，也要登记本次访问。
    // 只采用未筛选窗口给出的全局 maxNumber，不使用页尾楼号、置顶楼号或总条数。
    if (_active &&
        _loaded &&
        _key != null &&
        state != null &&
        state.phase == ThreadDetailPhase.ready &&
        state.window != null &&
        state.floorAuthorId == null &&
        !state.isRefreshing &&
        !state.isLoadingFloors &&
        reading.enabled &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
        (_confirmedBound == null || state.maxNumber > _confirmedBound!)) {
      _confirmedBound = state.maxNumber;
      unawaited(history.confirm(_key!, state.maxNumber));
    }
    if (!_canSample) return;
    _idle = Timer(const Duration(milliseconds: 650), _save);
  }

  void _save() {
    if (!_canSample) return;
    final state = _state!;
    final anchor = reading.visibleBookmark;
    if (anchor == null ||
        !state.floors
            .skip(state.pinnedFloors.length)
            .any(
              (floor) =>
                  !floor.isDeleted &&
                  floor.id == anchor.id &&
                  floor.floorNumber == anchor.number,
            ) ||
        anchor.number == null ||
        anchor.number! <= 0 ||
        !anchor.offset.isFinite) {
      return;
    }
    final point = (
      postId: anchor.id,
      number: anchor.number!,
      offset: anchor.offset.roundToDouble(),
    );
    if (_saved == point) return;
    _saved = point;
    unawaited(history.save(_key!, point));
  }

  void dispose() {
    _generation++;
    _idle?.cancel();
  }
}

/// 只在看得到分界或自然序列起点时显示。窗口全在分界之后时，
/// 不能将任意一页的边缘误标成第一条新楼层。
String? firstNewFloor(ThreadDetailState state, int previousBound) {
  if (state.floorAuthorId != null) return null;
  final oldest = state.floorOrder == ThreadFloorOrder.oldest;
  var lowerKnown = oldest ? !state.hasBefore : !state.hasMore;
  ThreadFloorModel? first;
  for (final floor in state.floors.skip(state.pinnedFloors.length)) {
    final number = floor.floorNumber;
    if (floor.isDeleted || number == null) continue;
    if (number <= previousBound) {
      lowerKnown = true;
    } else if (first == null || number < first.floorNumber!) {
      first = floor;
    }
  }
  return lowerKnown || first?.floorNumber == previousBound + 1
      ? first?.id
      : null;
}
