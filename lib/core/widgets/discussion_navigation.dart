import 'package:flutter/foundation.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';

typedef DiscussionLocatedTarget = ({String id, bool clearedAuthor});
typedef DiscussionLocator<S> =
    Future<DiscussionLocatedTarget?> Function({
      int? number,
      String? postId,
      required S scope,
      required bool Function() active,
    });

/// 页面内一次跳转与一次返回，不保存到磁盘或跨页面共享。
class DiscussionNavigation<S> extends ChangeNotifier {
  DiscussionNavigation({
    required this.reading,
    required this.currentScope,
    required this.locate,
    this.onReturnStarted,
  });

  final ReadingQuickScrollController reading;
  final S Function() currentScope;
  final DiscussionLocator<S> locate;
  final VoidCallback? onReturnStarted;
  ({ReadingBookmark bookmark, S scope})? _previous;
  ({double offset, S scope})? _leading;
  var _epoch = 0;
  var _disposed = false;
  ({int? number, String? id, S scope, bool returning})? _pendingTarget;
  Future<DiscussionLocatedTarget?>? _pending;
  bool Function()? _pendingActive;

  String? targetId;
  double? targetOffset;
  ReadingBookmark? targetBookmark;
  int revision = 0;
  bool get canReturn => _previous != null || _leading != null;

  void forgetPrevious() {
    _previous = null;
    _leading = null;
  }

  /// 从回复跳至原楼层时，原楼层已在列表顶部，无需另发定位请求。
  void rememberReturn(ReadingBookmark bookmark) {
    _leading = null;
    _previous = (bookmark: bookmark, scope: currentScope());
  }

  Future<bool> jump(int number, bool Function() active) async =>
      (await _navigate(
        number: number,
        scope: currentScope(),
        active: active,
      ))?.clearedAuthor ??
      false;

  /// 发布、最新发言和外部坐标共用数字跳转的请求代次与返回书签。
  Future<DiscussionLocatedTarget?> goToPost(
    String postId, {
    S? scope,
    required bool Function() active,
    bool rememberPrevious = true,
    double? entryOffset,
    ReadingBookmark? fallback,
  }) => _navigate(
    postId: postId,
    scope: scope ?? currentScope(),
    active: active,
    rememberPrevious: rememberPrevious,
    entryOffset: entryOffset,
    fallback: fallback,
  );

  Future<void> returnToPrevious({bool Function()? active}) async {
    final leading = _leading;
    if (leading != null && (active?.call() ?? true)) {
      final controller = reading.scrollController;
      if (leading.scope == currentScope() && controller.hasClients) {
        onReturnStarted?.call();
        cancelPending();
        final position = controller.position;
        controller.jumpTo(
          leading.offset.clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
      }
      forgetPrevious();
      return;
    }
    final previous = _previous;
    if (previous == null) return;
    await _navigate(
      postId: previous.bookmark.id,
      scope: previous.scope,
      active: active ?? () => true,
      rememberPrevious: false,
      restore: previous.bookmark,
    );
  }

  Future<DiscussionLocatedTarget?> _navigate({
    int? number,
    String? postId,
    required S scope,
    required bool Function() active,
    bool rememberPrevious = true,
    ReadingBookmark? restore,
    double? entryOffset,
    ReadingBookmark? fallback,
  }) {
    if (_disposed || !active()) return Future.value();
    final key = (
      number: number,
      id: postId,
      scope: scope,
      returning: restore != null,
    );
    if (_pending != null &&
        _pendingTarget == key &&
        _pendingActive?.call() == true) {
      return _pending!;
    }
    if (restore != null) onReturnStarted?.call();
    final epoch = ++_epoch;
    final bookmark = rememberPrevious
        ? reading.captureBookmark() ?? fallback
        : null;
    final previousScope = currentScope();
    final scroll = reading.scrollController;
    final leadingOffset =
        rememberPrevious && bookmark == null && scroll.hasClients
        ? scroll.offset
        : null;
    bool isActive() => !_disposed && epoch == _epoch && active();
    _pendingTarget = key;
    _pendingActive = isActive;
    return _pending = () async {
      try {
        final target = await locate(
          number: number,
          postId: postId,
          scope: scope,
          active: isActive,
        );
        if (!isActive() || target == null) return null;
        if (restore != null) {
          forgetPrevious();
        } else if (rememberPrevious) {
          // 无楼号的正文和原楼层在同一排序、同一子贴中始终位于列表最前面。
          _leading = leadingOffset != null && previousScope == currentScope()
              ? (offset: leadingOffset, scope: previousScope)
              : null;
          _previous = bookmark == null
              ? null
              : (bookmark: bookmark, scope: previousScope);
        }
        targetId = target.id;
        targetOffset = restore?.offset ?? entryOffset;
        targetBookmark = restore;
        revision++;
        notifyListeners();
        return target;
      } on Object {
        if (!isActive()) return null;
        rethrow;
      } finally {
        if (epoch == _epoch) {
          _pending = null;
          _pendingTarget = null;
          _pendingActive = null;
        }
      }
    }();
  }

  /// 用户继续阅读或启动其他操作时，只撤销尚未提交的跳转，保留当前坐标和书签。
  bool cancelPending() {
    final pending = _pending != null;
    _epoch++;
    _pending = null;
    _pendingTarget = null;
    _pendingActive = null;
    return pending;
  }

  void cancelTarget() {
    cancelPending();
    targetId = null;
    targetOffset = null;
    targetBookmark = null;
  }

  void clear() {
    cancelTarget();
    forgetPrevious();
  }

  @override
  void dispose() {
    _disposed = true;
    clear();
    super.dispose();
  }
}
