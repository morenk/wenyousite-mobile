import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/editor/quill_document_range.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/features/editor/application/mention_candidates_controller.dart';
import 'package:wenyousite_mobile/features/editor/domain/mention_models.dart';
import 'package:wenyousite_mobile/features/editor/presentation/literal_text_quill_controller.dart';
import 'package:wenyousite_mobile/features/editor/presentation/mention_results.dart';

class MentionSuggestions extends ConsumerStatefulWidget {
  const MentionSuggestions({
    required this.controller,
    required this.focusNode,
    required this.threadId,
    required this.enabled,
    this.debounce = const Duration(milliseconds: 180),
    super.key,
  });

  final QuillController controller;
  final FocusNode focusNode;
  final String? threadId;
  final bool enabled;
  final Duration debounce;

  @override
  ConsumerState<MentionSuggestions> createState() => MentionSuggestionsState();
}

class MentionSuggestionsState extends ConsumerState<MentionSuggestions> {
  final OverlayPortalController _overlayController = OverlayPortalController(
    debugLabel: 'mention-suggestions',
  );
  final _visiblePanel = GlobalKey();
  final _results = GlobalKey<MentionResultsState>();
  Timer? _timer;
  ActiveMentionQuery? _active;
  ActiveMentionQuery? _dismissed;
  bool _debouncing = false;
  bool _inserting = false;
  bool _measurementPending = false;
  Rect? _localCaret;
  String get _thread => widget.threadId?.trim() ?? '';

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    widget.focusNode.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
  }

  @override
  void didUpdateWidget(covariant MentionSuggestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_sync);
      widget.focusNode.addListener(_sync);
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.focusNode != widget.focusNode ||
        oldWidget.threadId != widget.threadId ||
        oldWidget.enabled != widget.enabled) {
      _dismissed = null;
      _sync(force: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.controller.removeListener(_sync);
    widget.focusNode.removeListener(_sync);
    super.dispose();
  }

  QuillRawEditorState? get _rawEditor =>
      widget.focusNode.context?.findAncestorStateOfType<QuillRawEditorState>();

  bool get _editorFocused =>
      widget.focusNode.context == null || widget.focusNode.hasFocus;

  ActiveMentionQuery? _current() {
    final controller = widget.controller;
    final selection = controller.selection;
    if (!widget.enabled ||
        controller.readOnly ||
        !_editorFocused ||
        !selection.isValid ||
        !selection.isCollapsed) {
      return null;
    }
    return _detectQueryAt(selection.baseOffset);
  }

  void _sync({bool force = false}) {
    if (!mounted || _inserting) return;
    final query = _current();
    if (_editorFocused && _dismissed != query) _dismissed = null;
    final next = _dismissed == null ? query : null;
    if (!force && next == _active) return;
    _timer?.cancel();
    final thread = _thread;
    setState(() {
      if (force || _active?.start != next?.start) _localCaret = null;
      _active = next;
      _debouncing = next != null && thread.isNotEmpty;
    });
    _syncOverlay();
    if (!_debouncing || next == null) return;
    _timer = Timer(widget.debounce, () {
      if (!mounted || !identical(_active, next) || _thread != thread) return;
      if (_current() != next) {
        _sync();
        return;
      }
      setState(() => _debouncing = false);
      unawaited(
        ref
            .read(mentionCandidatesControllerProvider(thread).notifier)
            .search(next.query, force: true),
      );
    });
  }

  void _dismiss({bool focus = true}) {
    if (_active == null) return;
    _dismissed = _active;
    _sync();
    if (focus) widget.focusNode.requestFocus();
  }

  /// 在 Quill 执行缩进与移动光标之前，仅接管当前菜单需要的键。
  KeyEventResult? handleKey(KeyEvent event) {
    final active = _active;
    if (active == null ||
        !widget.focusNode.hasPrimaryFocus ||
        event is KeyUpEvent ||
        !_overlayController.isShowing ||
        _visiblePanel.currentContext == null) {
      return null;
    }
    if (!const [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.tab,
    ].contains(event.logicalKey)) {
      return null;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return null;
    }
    final composing = _rawEditor?.currentTextEditingValue?.composing;
    if (composing != null && composing.isValid && !composing.isCollapsed) {
      return null;
    }
    if (_current() != active) return null;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _dismiss();
      return KeyEventResult.handled;
    }
    if (_debouncing || _thread.isEmpty) return null;
    final results = _results.currentState;
    final current = ref.read(mentionCandidatesControllerProvider(_thread));
    if (results == null ||
        current.phase != MentionCandidatesPhase.ready ||
        current.query != active.query ||
        !identical(current.result, results.widget.result)) {
      return null;
    }
    return results.handleKey(event) ? KeyEventResult.handled : null;
  }

  void _insert(
    ActiveMentionQuery active,
    MentionCandidatesState snapshot,
    MentionCandidate? user,
  ) {
    // 回调可能在换词、切号或查询失效后才到达，此时不能覆盖光标下的新正文。
    if (!mounted ||
        _debouncing ||
        !identical(_active, active) ||
        _current() != active ||
        _thread.isEmpty ||
        !identical(
          ref.read(mentionCandidatesControllerProvider(_thread)),
          snapshot,
        ) ||
        snapshot.phase != MentionCandidatesPhase.ready ||
        snapshot.query != active.query) {
      return;
    }
    final result = snapshot.result;
    if (user == null
        ? !result.showAllPlayers(active.query)
        : !result.visibleUsers.contains(user)) {
      return;
    }
    final embed = Embeddable(MarkdownDeltaCodec.mentionEmbed, {
      'version': 1,
      'kind': user == null ? 'all_players' : 'user',
      'label': user?.label ?? '@全体玩家',
      if (user != null) 'userId': user.id,
      if (user?.mentionHref != null) 'sourceHref': user!.sourceHref,
    });

    final controller = widget.controller;
    final document = controller.document;
    final insertion = Delta()..insert(embed.toJson());
    if (readQuillDocumentRange(document, active.end, 1) != ' ') {
      insertion.insert(
        ' ',
        controller is LiteralTextQuillController
            ? {MarkdownDeltaCodec.literalTextAttribute: true}
            : null,
      );
    }
    final after = TextSelection.collapsed(offset: active.start + 2);
    _timer?.cancel();
    _inserting = true;
    document.history.lastRecorded = 0;
    try {
      // 传入单份 Delta，提及和分隔符只占一次撤销；不改动原文已有的空格。
      controller.replaceText(active.start, active.length, insertion, after);
      if (controller.selection != after) {
        controller.updateSelection(after, ChangeSource.local);
      }
    } finally {
      document.history.lastRecorded = 0;
      _inserting = false;
    }
    _sync();
    widget.focusNode.requestFocus();
  }

  ActiveMentionQuery? _detectQueryAt(int cursor) {
    final start = cursor > mentionQueryWindow ? cursor - mentionQueryWindow : 0;
    final document = widget.controller.document;
    final text = readQuillDocumentRange(document, start, cursor - start);
    if (text == null) return null;
    final local = detectActiveMentionQuery(text, text.length);
    if (local == null) return null;
    final at = start + local.start;
    final styles = document.collectAllStyles(at, local.length);
    if (styles.any(
      (style) =>
          style.containsKey(Attribute.link.key) ||
          style.containsKey(Attribute.inlineCode.key) ||
          style.containsKey(Attribute.codeBlock.key),
    )) {
      return null;
    }
    return ActiveMentionQuery(start: at, end: cursor, query: local.query);
  }

  void _syncOverlay() {
    // 切换账号、编辑器或主题时可能正处于构建帧。延迟绘制，点击资格已同步作废。
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncOverlay();
      });
    } else if (_active == null) {
      if (_overlayController.isShowing) _overlayController.hide();
    } else if (!_overlayController.isShowing) {
      _overlayController.show();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(viewerScopeProvider, (previous, next) {
      if (previous == null || _active == null) return;
      if (previous.session != next.session) {
        _dismiss(focus: false);
      } else {
        _sync(force: true);
      }
    });
    // 先订阅再允许发起请求，避免快速响应早于浮层首帧时被自动释放。
    final state = widget.enabled && _thread.isNotEmpty
        ? ref.watch(mentionCandidatesControllerProvider(_thread))
        : null;
    // 同一查询在正文中折行或随画布滚动时，只需刷新位置。
    return ListenableBuilder(
      listenable: Listenable.merge([
        if (_active != null) ...[
          widget.controller,
          _rawEditor?.scrollController,
        ],
      ]),
      builder: (context, _) => OverlayPortal.overlayChildLayoutBuilder(
        controller: _overlayController,
        overlayLocation: OverlayChildLocation.rootOverlay,
        overlayChildBuilder: (context, info) =>
            _buildOverlay(context, info, state),
        child: const SizedBox.shrink(),
      ),
    );
  }

  // Quill 在文字重新排版时尚不能读取光标。帧末只缓存文档内坐标，
  // 滚动中使用当帧的变换映射到根浮层，避免候选落后正文一帧。
  void _measureAfterLayout() {
    if (_measurementPending) return;
    _measurementPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measurementPending = false;
      if (!mounted || _active == null) return;
      final next = _measureCaret();
      if (next != _localCaret) setState(() => _localCaret = next);
    });
  }

  Rect? _measureCaret() {
    final raw = _rawEditor;
    final selection = widget.controller.selection;
    if (raw == null ||
        !raw.mounted ||
        !selection.isValid ||
        !selection.isCollapsed ||
        selection.extentOffset >= widget.controller.document.length) {
      return null;
    }
    final editor = raw.renderEditor;
    if (!editor.attached || !editor.hasSize) return null;
    return editor.getLocalRectForCaret(selection.extent);
  }

  Rect? _caretInOverlay(QuillRawEditorState raw) {
    final local = _localCaret;
    if (local == null || !raw.mounted) return null;
    final editor = raw.renderEditor;
    if (!editor.attached) return null;
    final overlay = Overlay.of(
      context,
      rootOverlay: true,
    ).context.findRenderObject();
    final caret = MatrixUtils.transformRect(
      editor.getTransformTo(overlay),
      local,
    );
    return caret.isFinite ? caret : null;
  }

  Widget _buildOverlay(
    BuildContext context,
    OverlayChildLayoutInfo info,
    MentionCandidatesState? state,
  ) {
    final active = _active;
    if (active == null) return const SizedBox.shrink();
    final tokens = context.wenyouTokens;
    final media = MediaQuery.of(context);
    // 在正文布局后读取实际光标。空间不足时先收紧列表，再改到光标上方。
    final canvas = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final height = info.overlaySize.height;
    final keyboardGap = media.size.width <= 400 && media.viewInsets.bottom > 0
        ? tokens.minimumTouchTarget + tokens.space16
        : tokens.space8;
    final keyboard =
        math.max(media.viewInsets.bottom, media.padding.bottom) + keyboardGap;
    final lower = math.min(
      height - keyboard,
      canvas.bottom > 0 ? canvas.bottom - tokens.space8 : height,
    );
    final safeTop = media.padding.top + tokens.space8;
    final top = math.max(safeTop, canvas.top);
    final target = tokens.minimumTouchTarget;
    final raw = canvas.isEmpty ? null : _rawEditor;
    Rect? caret;
    if (raw != null) {
      _measureAfterLayout();
      caret = _caretInOverlay(raw);
      if (caret == null) return const SizedBox.shrink();
    }
    final below =
        lower - math.max(top + target, (caret?.bottom ?? top) + tokens.space4);
    final upper = math.min(lower, (caret?.top ?? top) - tokens.space4);
    final above = upper - top;
    final placeAbove = below < target * 2 && (above > below || below < target);
    final bottom = height - (placeAbove ? upper : lower);
    final space = placeAbove
        ? (above >= target ? above : upper - safeTop)
        : below;
    if (space < target) return const SizedBox.shrink();
    final maxPanelHeight = math.min(space, 200.0);
    final panel = state == null
        ? _MentionPanel(
            key: const Key('mention-context-required'),
            title: '提及',
            onDismiss: _dismiss,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('请先保存到云端草稿'),
            ),
          )
        : _buildCandidatesPanel(state, active);
    return Padding(
      padding: EdgeInsets.fromLTRB(tokens.space8, 0, tokens.space8, bottom),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 600,
              maxHeight: maxPanelHeight,
            ),
            child: TextFieldTapRegion(key: _visiblePanel, child: panel),
          ),
        ),
      ),
    );
  }

  Widget _buildCandidatesPanel(
    MentionCandidatesState state,
    ActiveMentionQuery active,
  ) {
    final matchesQuery = state.query == active.query;
    final loading =
        _debouncing ||
        !matchesQuery ||
        state.phase == MentionCandidatesPhase.idle ||
        state.phase == MentionCandidatesPhase.loading;
    return _MentionPanel(
      key: const Key('mention-suggestions'),
      title: '提及',
      onDismiss: _dismiss,
      child: loading
          ? const _MentionStatus(
              key: Key('mention-loading'),
              icon: SizedBox.square(
                dimension: 18,
                child: WenyouCircularProgressIndicator(strokeWidth: 2),
              ),
              message: '查找中…',
            )
          : switch (state.phase) {
              MentionCandidatesPhase.failed => _MentionFailure(
                failure: state.failure!,
                onRetry: () {
                  if (!mounted ||
                      !identical(active, _active) ||
                      _thread.isEmpty) {
                    return;
                  }
                  final provider = mentionCandidatesControllerProvider(_thread);
                  if (identical(state, ref.read(provider))) {
                    unawaited(ref.read(provider.notifier).retry());
                  }
                },
              ),
              MentionCandidatesPhase.ready =>
                state.result.visibleUsers.isEmpty &&
                        !state.result.showAllPlayers(active.query)
                    ? _MentionStatus(
                        key: const Key('mention-empty'),
                        icon: const WenyouIcon(WenyouIconIds.actionMention),
                        message: state.result.identitiesUnavailable
                            ? '暂时无法提及用户'
                            : '暂无匹配用户',
                      )
                    : MentionResults(
                        key: _results,
                        result: state.result,
                        showAllPlayers: state.result.showAllPlayers(
                          active.query,
                        ),
                        onAllPlayers: () => _insert(active, state, null),
                        onUser: (candidate) =>
                            _insert(active, state, candidate),
                      ),
              _ => const SizedBox.shrink(),
            },
    );
  }
}

class _MentionPanel extends StatelessWidget {
  const _MentionPanel({
    required this.title,
    required this.onDismiss,
    required this.child,
    super.key,
  });

  final String title;
  final VoidCallback onDismiss;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final close = IconButton(
      key: const Key('mention-dismiss'),
      tooltip: '关闭提及候选',
      onPressed: onDismiss,
      icon: const WenyouIcon(WenyouIconIds.actionClose),
    );
    final body = child is MentionResults
        ? child
        : SingleChildScrollView(primary: false, child: child);
    return RepaintBoundary(
      key: const Key('mention-floating-panel'),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: '提及候选',
        child: Material(
          elevation: 4,
          color: Theme.of(context).colorScheme.surface,
          shadowColor: Theme.of(
            context,
          ).colorScheme.shadow.withValues(alpha: 0.14),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: tokens.border),
            borderRadius: BorderRadius.circular(tokens.radiusPanel),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxHeight < tokens.minimumTouchTarget * 3) {
                return Padding(
                  padding: child is MentionResults
                      ? EdgeInsets.zero
                      : EdgeInsets.symmetric(horizontal: tokens.space8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: body),
                      close,
                    ],
                  ),
                );
              }
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  tokens.space8,
                  0,
                  tokens.space8,
                  tokens.space8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: tokens.minimumTouchTarget,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.wenyouLabel,
                            ),
                          ),
                          close,
                        ],
                      ),
                    ),
                    Flexible(child: body),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MentionStatus extends StatelessWidget {
  const _MentionStatus({required this.icon, required this.message, super.key});

  final Widget icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: context.wenyouTokens.minimumTouchTarget,
      ),
      child: Row(
        children: [
          icon,
          SizedBox(width: context.wenyouTokens.space8),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

class _MentionFailure extends StatelessWidget {
  const _MentionFailure({required this.failure, required this.onRetry});

  final ApiFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final detail = wenyouFailureDetail(failure);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          failure.userMessage,
          style: Theme.of(context).textTheme.wenyouCompactBody.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
        if (detail != null) Text(detail),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('mention-retry'),
            onPressed: onRetry,
            icon: const WenyouIcon(WenyouIconIds.actionRefresh),
            label: const Text('重试'),
          ),
        ),
      ],
    );
  }
}
