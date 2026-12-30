import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/editor_toolbar_preference.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/diagnostics/diagnostic_widgets.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_service.dart';
import 'package:wenyousite_mobile/core/widgets/reply_content_validation.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/drafts/application/content_drafts_controller.dart';
import 'package:wenyousite_mobile/features/drafts/presentation/content_drafts_sheet.dart';
import 'package:wenyousite_mobile/features/editor/editor.dart';
import 'package:wenyousite_mobile/features/media/presentation/editor_image_crop_dialog.dart';
import 'package:wenyousite_mobile/features/posts/application/post_composer_draft.dart';
import 'package:wenyousite_mobile/features/posts/application/post_composer_drafts.dart';
import 'package:wenyousite_mobile/features/posts/application/post_controllers.dart';
import 'package:wenyousite_mobile/features/posts/application/post_identity_preference_ports.dart';
import 'package:wenyousite_mobile/features/posts/application/post_identity_selection.dart';
import 'package:wenyousite_mobile/features/posts/application/post_publish_draft.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_composer_diagnostics.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_composer_sheet_layout.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_identity_composer_bar.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_identity_submission.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_reply_context.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/stickers/presentation/sticker_widgets.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_models.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_ports.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_widgets.dart';

export 'package:wenyousite_mobile/features/posts/application/post_composer_draft.dart'
    show PostComposerDraft, setPostComposerDraft;

export 'post_composer_launcher.dart' show showPostComposerSheet;

typedef PostComposerToolbarInteractionChanged =
    void Function(bool open, double requiredHeight);

class PostComposerSheet extends ConsumerStatefulWidget {
  const PostComposerSheet({
    required this.target,
    required this.baseline,
    required this.onClose,
    this.onDraftChanged,
    this.supportsRpIdentity = false,
    this.publishDraft,
    this.localDraftTarget,
    this.initialInsertion,
    this.expanded = false,
    this.onResize,
    this.onToggleExpanded,
    this.onToolbarInteractionChanged,
    this.onMinimumHeightRequired,
    this.onDismissEnabledChanged,
    super.key,
  });

  final PostComposerTarget target;
  final bool supportsRpIdentity;
  final PostPublishDraft? publishDraft;
  final String? localDraftTarget;
  final String? initialInsertion;
  final PostComposerBaseline baseline;
  final ValueChanged<PostItem?> onClose;
  final ValueChanged<PostComposerDraft?>? onDraftChanged;
  final bool expanded;
  final ValueChanged<double>? onResize;
  final VoidCallback? onToggleExpanded;
  final PostComposerToolbarInteractionChanged? onToolbarInteractionChanged;
  final ValueChanged<double>? onMinimumHeightRequired;
  final ValueChanged<bool>? onDismissEnabledChanged;

  @override
  ConsumerState<PostComposerSheet> createState() => PostComposerSheetState();
}

class PostComposerSheetState extends ConsumerState<PostComposerSheet>
    with WidgetsBindingObserver {
  late final RichEditorSession _editorSession;
  late final Object _openedSessionScope;
  final WenyouEditorToolbarController _toolbarController =
      WenyouEditorToolbarController();
  final GlobalKey _sheetMeasureKey = GlobalKey();
  final GlobalKey _canvasMeasureKey = GlobalKey();
  final GlobalKey _toolbarMeasureKey = GlobalKey();
  bool _closing = false;
  bool _preparingClose = false;
  bool? _reportedDismissEnabled;
  int _toolbarInteractionGeneration = 0;
  int _minimumHeightGeneration = 0;
  late final EditorPendingImages _pendingImages;
  PostIdentitySelection? _identitySelection;
  final _newIdentityDraft = ThreadIdentityEditorDraft();
  bool _publishing = false;
  bool _initializingDraft = true;
  final _diagnostics = PostComposerDiagnostics();
  final Object _contentDraftSessionKey = Object();

  bool get _uploading => _pendingImages.hasPending;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openedSessionScope = ref.read(sessionScopeProvider);
    if (widget.supportsRpIdentity && widget.target.postId == null) {
      _identitySelection = PostIdentitySelection(
        ref.read(threadIdentityRepositoryProvider),
        widget.target.threadId,
        preferences: ref.read(postIdentityPreferenceStoreProvider),
        accountId: ref.read(sessionScopeProvider).accountId,
      );
      _identitySelection!.restore(
        selected: widget.publishDraft?.mode,
        token: widget.publishDraft?.identityToken,
        id: widget.publishDraft?.identityId,
      );
      _identitySelection!.addListener(_onIdentityChanged);
    }
    _editorSession = RichEditorSession(
      onToolbarShortcut: _toolbarController.handleShortcut,
      preparePastedFonts: (delta) =>
          prepareDynamicFontPaste(delta, ref.read(textFontServiceProvider)),
      initialMarkdown: widget.target.initialContent,
      initialMediaDisplays: widget.baseline.mediaDisplays,
      initialMediaAudios: widget.baseline.mediaAudios,
      mentionLabels: widget.baseline.mentionLabels,
      clipboardScope: _openedSessionScope,
      blockAlignment: ref.read(appCapabilitiesProvider).markdownAlignment,
      imageAlignment: ref.read(appCapabilitiesProvider).markdownImageAlignment,
      initialSelection: RichEditorSelectionPlacement.end,
      onMarkdownChanged: (markdown) {
        if (_closing || ref.read(sessionScopeProvider) != _openedSessionScope) {
          return;
        }
        ref
            .read(postComposerControllerProvider(widget.target).notifier)
            .updateContent(markdown);
        ref
            .read(
              contentDraftsControllerProvider(_contentDraftSessionKey).notifier,
            )
            .updateAutoSaveContent(markdown);
        _notifyDraft(markdown);
      },
    )..addListener(_onEditorSessionChanged);
    _pendingImages = EditorPendingImages(
      caretDestination: isSharedPostComposerTarget(widget.target)
          ? jsonEncode([
              postComposerLegacyDraftKey(widget.target),
              widget.target.version,
            ])
          : null,
      captureMetadata: () => _publishDraft().toJson(),
      restoreMetadata: (value) {
        final restored = PostPublishDraft.fromJson(value);
        if (restored == null) return;
        _identitySelection?.restore(
          selected: restored.mode,
          token: restored.identityToken,
          id: restored.identityId,
        );
        if (restored.pending case final pending?) {
          ref
              .read(postComposerControllerProvider(widget.target).notifier)
              .restorePendingCreate(pending);
        }
      },
      ref: ref,
      editor: _editorSession,
      target:
          widget.localDraftTarget ??
          'post:${postComposerDraftKey(widget.target)}',
      baseline: widget.target.postId == null
          ? null
          : jsonEncode([
              widget.baseline.postId,
              widget.baseline.version,
              widget.baseline.content,
            ]),
      confirmRestore: () async => await showWenyouConfirmationDialog(
        context: context,
        title: '正文已有更新',
        message: '本机仍有之前的草稿。恢复后发布会覆盖当前正文；选择使用最新版会丢弃这份本机草稿。',
        confirmLabel: '恢复本机草稿',
        cancelLabel: '使用最新版',
        useRootNavigator: false,
        tone: WenyouConfirmationTone.destructive,
      ),
    )..addListener(_onPendingImagesChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_restoreWithInsertion());
      }
    });
  }

  Future<void> _restoreWithInsertion() async {
    try {
      if (widget.publishDraft?.pending case final pending?) {
        ref
            .read(postComposerControllerProvider(widget.target).notifier)
            .restorePendingCreate(pending);
      }
      await _pendingImages.restore();
      if (!mounted || _pendingImages.saveFailure != null) return;
      final state = ref.read(postComposerControllerProvider(widget.target));
      final restoredContent = _editorSession.localMarkdown;
      final content = mergePostComposerInsertion(
        content: restoredContent,
        insertion: widget.initialInsertion,
        pending: state.hasAmbiguousCreate,
      );
      if (content != restoredContent) {
        _editorSession.applyExternalMarkdown(
          content,
          selection: RichEditorSelectionPlacement.end,
        );
        if (!_pendingImages.hasPending) {
          _editorSession.onMarkdownChanged(content);
        }
      }
      await _identitySelection?.refresh(
        useRecentChoice:
            restoredContent.trim().isEmpty &&
            !_pendingImages.hasPending &&
            !state.hasAmbiguousCreate,
      );
    } finally {
      if (mounted) setState(() => _initializingDraft = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _pendingImages.pause(
        preserveAudioSelection: state != AppLifecycleState.detached,
      );
      unawaited(_editorSession.flush().then((_) => _pendingImages.save()));
    } else if (state == AppLifecycleState.resumed) {
      _pendingImages.resume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pendingImages
      ..removeListener(_onPendingImagesChanged)
      ..dispose();
    _editorSession
      ..removeListener(_onEditorSessionChanged)
      ..dispose();
    _toolbarController.dispose();
    _identitySelection?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionScopeProvider, (previous, next) {
      if (next == _openedSessionScope || _closing) return;
      _closeForSessionChange();
    });
    final provider = postComposerControllerProvider(widget.target);
    final state = ref.watch(provider);
    final contentDraftsState = ref.watch(
      contentDraftsControllerProvider(_contentDraftSessionKey),
    );

    _editorSession.scheduleExternalMarkdown(
      markdown: state.content,
      revision: state.documentRevision,
      selection: RichEditorSelectionPlacement.end,
    );
    final tokens = context.wenyouTokens;
    final locked =
        state.isSubmitting ||
        _publishing ||
        _pendingImages.restoring ||
        _initializingDraft;
    final showIdentityBar = _identitySelection?.showComposerBar == true;
    final destination = PostReplyContext.of(context)?.destination;
    final hasSupportContent =
        showIdentityBar ||
        state.failure != null ||
        _editorSession.codecFailure != null ||
        _editorSession.operationFailure != null ||
        _editorSession.issues.isNotEmpty ||
        _pendingImages.hasPending ||
        _pendingImages.waitingToPublish;
    _scheduleMinimumHeightCheck(hasSupportContent);
    _reportDismissEnabled(!state.isSubmitting && !_closing && !_preparingClose);
    _editorSession.readOnly = locked || state.hasAmbiguousCreate;
    return KeyedSubtree(
      key: const Key('post-composer-sheet'),
      child: Column(
        key: _sheetMeasureKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PostComposerSheetHeader(
            label: widget.target.label,
            replyTitle: destination == null
                ? null
                : ReplyTargetTitle(
                    target: widget.target,
                    destination: destination,
                    focusNode: _editorSession.focusNode,
                  ),
            identity: !showIdentityBar
                ? null
                : PostIdentityComposerBar(
                    selection: _identitySelection!,
                    locked: locked || state.hasAmbiguousCreate,
                    onSettings: _editIdentity,
                  ),
            expanded: widget.expanded,
            onResize: widget.onResize,
            onToggleExpanded: widget.onToggleExpanded,
          ),
          const Divider(height: 1),
          if (state.failure != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.space12,
                tokens.space12,
                tokens.space12,
                0,
              ),
              child: WenyouStatusBanner(
                key: const Key('post-composer-failure'),
                message: state.failure!.reason == FailureReason.localPersistence
                    ? '本机草稿保存失败，尚未发表，请重试。'
                    : state.failure!.businessCode == 40011
                    ? '发表失败，请重试。'
                    : UserFacingFailure.fromApi(state.failure).message,
                detail: _requestDetail(state.failure),
                tone: WenyouStatusTone.error,
                action: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CopyDiagnosticButton(failure: state.failure),
                    if (state.failure?.businessCode == 40002 &&
                        widget.target.kind == PostComposerKind.upsertBody &&
                        widget.target.postId == null)
                      TextButton(
                        onPressed: locked
                            ? null
                            : () {
                                ref.read(visibilityCacheInvalidatorProvider)();
                                unawaited(_requestClose());
                              },
                        child: const Text('保留草稿并查看已有正文'),
                      ),
                    if (state.conflict != null)
                      TextButton.icon(
                        key: const Key('post-composer-retry-conflict'),
                        onPressed: locked ? null : _confirmConflictRetry,
                        icon: const WenyouIcon(WenyouIconIds.actionSync),
                        label: const Text('用当前正文覆盖最新版'),
                      ),
                  ],
                ),
              ),
            ),
          if (_editorSession.codecFailure != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.space12,
                tokens.space12,
                tokens.space12,
                0,
              ),
              child: WenyouStatusBanner(
                message: '当前格式组合暂时不能安全保存。',
                detail: _editorSession.codecFailure,
                tone: WenyouStatusTone.error,
                action: CopyDiagnosticButton(
                  diagnosticId: _editorSession.diagnosticId,
                ),
              ),
            ),
          if (_editorSession.operationFailure != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.space12,
                tokens.space12,
                tokens.space12,
                0,
              ),
              child: WenyouStatusBanner(
                message: _editorSession.operationFailure!.message,
                tone: WenyouStatusTone.error,
              ),
            ),
          if (_editorSession.issues.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.space12,
                tokens.space12,
                tokens.space12,
                0,
              ),
              child: WenyouStatusBanner(
                message: '正文中有 ${_editorSession.issues.length} 处内容暂时无法编辑。',
                detail: '这些内容会原样保留。',
              ),
            ),
          EditorPublishWaiting(images: _pendingImages),
          PostComposerEditorRegion(
            mentionLabels: widget.baseline.mentionLabels,
            editorSession: _editorSession,
            pendingImages: _pendingImages,
            label: widget.target.label,
            placeholder: _placeholder(widget.target.kind),
            threadId: widget.target.threadId,
            locked: locked || state.hasAmbiguousCreate,
            canvasMeasureKey: _canvasMeasureKey,
            toolbarMeasureKey: _toolbarMeasureKey,
            toolbar: WenyouComposerDock(
              key: const Key('post-composer-toolbar'),
              textColor: ref.watch(editorTextColorConfigurationProvider),
              textFont: ref.watch(appCapabilitiesProvider).textFontSupported,
              layout: ref.watch(editorToolbarLayoutProvider),
              controller: _editorSession.controller,
              capabilities: WenyouEditorCapabilities.forAlignment(
                ref.watch(
                  appCapabilitiesProvider.select(
                    (capabilities) => capabilities.markdownAlignment,
                  ),
                ),
                imageAlignment: _editorSession.imageAlignment,
              ),
              surface: WenyouComposerSurface.expandableSheet,
              enabled:
                  !locked &&
                  !state.hasAmbiguousCreate &&
                  _editorSession.codecFailure == null,
              editorFocusNode: _editorSession.focusNode,
              onInsertImage: _insertImage,
              onInsertAudio:
                  ref.watch(appCapabilitiesProvider).audioUpload != null
                  ? _pendingImages.audios.pick
                  : null,
              onInsertHorizontalRule: _editorSession.insertHorizontalRule,
              onInsertSticker: ref.watch(stickersEnabledProvider)
                  ? _insertSticker
                  : null,
              onSaveDraft: _openContentDrafts,
              draftStatusLabel: _uploading
                  ? _pendingImages.localSaveLabel
                  : contentDraftsState.autoSaveToolbarLabel,
              onSubmit: _submit,
              submitEnabled: !locked && _editorSession.codecFailure == null,
              isSubmitting: state.isSubmitting || _publishing,
              submitLabel: _publishing
                  ? '正在发布…'
                  : state.hasAmbiguousCreate
                  ? '重试发表'
                  : _submitLabel(widget.target.kind),
              characterCount: _editorSession.characterCount,
              characterLimit: _editorSession.maximumSerializedLength,
              accountId: _pendingImages.isCurrent
                  ? _pendingImages.accountId
                  : null,
              toolbarController: _toolbarController,
              onInteractionChanged: _handleToolbarInteractionChanged,
            ),
          ),
        ],
      ),
    );
  }

  void _handleToolbarInteractionChanged(bool open) {
    final generation = ++_toolbarInteractionGeneration;
    if (!open) {
      widget.onToolbarInteractionChanged?.call(false, 0);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _toolbarInteractionGeneration) return;
      final requiredHeight = _minimumRequiredHeight();
      if (requiredHeight != null) {
        widget.onToolbarInteractionChanged?.call(true, requiredHeight);
      }
    });
  }

  void _scheduleMinimumHeightCheck(bool required) {
    final generation = ++_minimumHeightGeneration;
    if (!required) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _minimumHeightGeneration) return;
      final requiredHeight = _minimumRequiredHeight();
      if (requiredHeight != null) {
        widget.onMinimumHeightRequired?.call(requiredHeight);
      }
    });
  }

  double? _minimumRequiredHeight() {
    final sheet = _sheetMeasureKey.currentContext?.findRenderObject();
    final canvas = _canvasMeasureKey.currentContext?.findRenderObject();
    final toolbar = _toolbarMeasureKey.currentContext?.findRenderObject();
    if (sheet is! RenderBox || canvas is! RenderBox || toolbar is! RenderBox) {
      return null;
    }
    final fixedContentHeight = sheet.size.height - canvas.size.height;
    final minimumEditorHeight = context.wenyouTokens.minimumTouchTarget * 2;
    return fixedContentHeight + toolbar.size.height + minimumEditorHeight;
  }

  void _reportDismissEnabled(bool enabled) {
    if (_reportedDismissEnabled == enabled) return;
    _reportedDismissEnabled = enabled;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _reportedDismissEnabled != enabled) return;
      widget.onDismissEnabledChanged?.call(enabled);
    });
  }

  void requestCloseFromOutside() {
    if (_closing || _preparingClose) return;
    final state = ref.read(postComposerControllerProvider(widget.target));
    if (state.isSubmitting) return;
    unawaited(_requestClose());
  }

  void handleSystemBack() {
    if (_closing) return;
    if (_toolbarController.closeTray()) return;
    final state = ref.read(postComposerControllerProvider(widget.target));
    if (state.isSubmitting) return;
    unawaited(_requestClose());
  }

  void _onPendingImagesChanged() {
    if (!mounted || _closing) return;
    ref
        .read(contentDraftsControllerProvider(_contentDraftSessionKey).notifier)
        .pauseForLocalAttachments(_pendingImages.hasPending);
    setState(() {});
  }

  void _onEditorSessionChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _submit() => _diagnostics.submit(
    kind: widget.target.kind,
    content: ref.read(postComposerControllerProvider(widget.target)).content,
    failure: () => mounted
        ? ref.read(postComposerControllerProvider(widget.target)).failure
        : null,
    action: _submitContent,
  );

  Future<void> _submitContent() async {
    if (_publishing ||
        ref.read(postComposerControllerProvider(widget.target)).isSubmitting) {
      return;
    }
    setState(() => _publishing = true);
    _editorSession.readOnly = true;
    try {
      await withPreparedEditorPublish(
        waitForReady: _pendingImages.waitForReady,
        generation: () => _pendingImages.publishGeneration,
        isIntentCurrent: _pendingImages.isPublishIntentCurrent,
        isActive: () =>
            mounted &&
            !_closing &&
            ref.read(sessionScopeProvider) == _openedSessionScope,
        flush: _editorSession.flush,
        onNotReady: () async {
          if (await _pendingImages.revealFirstFailure() && mounted) {
            showWenyouSnackBar(context, '先处理未完成的图片');
          }
        },
        finishWaiting: _pendingImages.finishWaiting,
        submit: () async {
          await _submitReadyContent();
        },
      );
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _submitReadyContent() async {
    if (_closing || ref.read(sessionScopeProvider) != _openedSessionScope) {
      return;
    }
    final controller = ref.read(
      postComposerControllerProvider(widget.target).notifier,
    );
    // 发布以刚完成编码的文档为准；草稿恢复/附件完成不能依赖先前通知时机。
    controller.updateContent(_editorSession.localMarkdown);
    if (!validateReplyContent(context, _editorSession.localMarkdown)) return;
    final pending = ref
        .read(postComposerControllerProvider(widget.target))
        .pendingCreate;
    final selection = _identitySelection;
    if (pending == null && selection != null) {
      if (!await preparePostIdentity(context, selection)) return;
      if (!mounted ||
          _closing ||
          ref.read(sessionScopeProvider) != _openedSessionScope) {
        return;
      }
    }
    final result = await ref
        .read(postComposerControllerProvider(widget.target).notifier)
        .submit(
          identityId: _identitySelection?.mode == PostIdentityMode.rp
              ? _identitySelection?.identityId
              : null,
          identityToken: _identitySelection?.acceptedToken,
          identityMode: _identitySelection?.mode,
          legacySingleIdentity: ref
              .read(appCapabilitiesProvider)
              .legacySingleThreadIdentity,
          persistCreateIntent: _pendingImages.save,
        );
    if (!mounted) return;
    if (result == null) {
      await _pendingImages.save();
      if (!mounted || _closing) return;
      final code = ref
          .read(postComposerControllerProvider(widget.target))
          .failure
          ?.businessCode;
      if (code == 40011 && selection != null) {
        controller.prepareIdentityRetry();
        await preparePostIdentity(context, selection, force: true);
        if (mounted && !_closing) await _pendingImages.save();
      } else if (code == 40012) {
        showWenyouSnackBar(context, '提及对象已发生变化，请重新选择；草稿已保留。');
      }
      return;
    }
    if (_closing || ref.read(sessionScopeProvider) != _openedSessionScope) {
      return;
    }
    selection?.rememberPublishedIdentity(result.author.rpIdentity?.id);
    final cleaned = await _pendingImages.clear();
    if (!mounted) return;
    if (!cleaned) showWenyouSnackBar(context, _pendingImages.saveFailure!);
    widget.onDraftChanged?.call(null);
    setState(() => _closing = true);
    widget.onClose(result);
  }

  Future<void> _confirmConflictRetry() async {
    if (_closing ||
        _publishing ||
        ref.read(sessionScopeProvider) != _openedSessionScope) {
      return;
    }
    var intent = _pendingImages.publishGeneration;
    if (_pendingImages.hasPending) {
      setState(() => _publishing = true);
      _editorSession.readOnly = true;
      try {
        final readiness = _pendingImages.waitForReady();
        intent = _pendingImages.publishGeneration;
        if (!await readiness || !mounted) return;
      } finally {
        _pendingImages.finishWaiting();
        if (mounted) setState(() => _publishing = false);
      }
    }
    if (!await _editorSession.flush()) return;
    if (!mounted || !_pendingImages.isPublishIntentCurrent(intent)) return;
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      title: '覆盖最新版正文？',
      message: '正文已有更新。继续会用当前编辑器全文替换刚读取的最新版。',
      confirmLabel: '仍然覆盖',
      cancelLabel: '取消',
      useRootNavigator: false,
      tone: WenyouConfirmationTone.destructive,
    );
    if (!mounted) return;
    if (_closing ||
        ref.read(sessionScopeProvider) != _openedSessionScope ||
        confirmed != true ||
        !_pendingImages.isPublishIntentCurrent(intent)) {
      return;
    }
    await _diagnostics.submit(
      kind: widget.target.kind,
      content: ref.read(postComposerControllerProvider(widget.target)).content,
      failure: () => mounted
          ? ref.read(postComposerControllerProvider(widget.target)).failure
          : null,
      action: () async {
        final result = await ref
            .read(postComposerControllerProvider(widget.target).notifier)
            .retryConflict();
        if (!mounted) return;
        if (_closing ||
            ref.read(sessionScopeProvider) != _openedSessionScope ||
            result == null) {
          return;
        }
        final cleaned = await _pendingImages.clear();
        if (!mounted) return;
        if (!cleaned) showWenyouSnackBar(context, _pendingImages.saveFailure!);
        widget.onDraftChanged?.call(null);
        setState(() => _closing = true);
        widget.onClose(result);
      },
    );
  }

  Future<void> _requestClose() async {
    if (_closing ||
        _preparingClose ||
        ref.read(sessionScopeProvider) != _openedSessionScope) {
      return;
    }
    final composerState = ref.read(
      postComposerControllerProvider(widget.target),
    );
    if (composerState.isSubmitting) return;
    _preparingClose = true;
    _reportDismissEnabled(false);
    _pendingImages.pause();
    if (!_editorSession.canCloseProtectedSource &&
        !await _editorSession.flush()) {
      _preparingClose = false;
      _pendingImages.resume();
      _reportDismissEnabled(true);
      return;
    }
    if (!mounted ||
        _closing ||
        ref.read(sessionScopeProvider) != _openedSessionScope) {
      return;
    }
    if (!await _pendingImages.save()) {
      _preparingClose = false;
      _pendingImages.resume();
      _reportDismissEnabled(true);
      return;
    }
    final current = ref.read(postComposerControllerProvider(widget.target));
    _notifyDraft(current.content);
    setState(() => _closing = true);
    widget.onClose(null);
  }

  void _notifyDraft(String content) {
    widget.onDraftChanged?.call(
      widget.baseline.draftFor(
        content,
        displays: _editorSession.mediaDisplays,
        audios: _editorSession.mediaAudios,
        publishDraft:
            _identitySelection != null ||
                ref
                        .read(postComposerControllerProvider(widget.target))
                        .pendingCreate !=
                    null
            ? _publishDraft()
            : null,
      ),
    );
  }

  PostPublishDraft _publishDraft() => PostPublishDraft(
    mode: _identitySelection?.mode,
    identityId: _identitySelection?.mode == PostIdentityMode.rp
        ? _identitySelection?.identityId
        : null,
    identityToken: _identitySelection?.acceptedToken,
    pending: ref
        .read(postComposerControllerProvider(widget.target))
        .pendingCreate,
  );

  void _onIdentityChanged() {
    if (!mounted || _closing) return;
    setState(() {});
    _notifyDraft(
      ref.read(postComposerControllerProvider(widget.target)).content,
    );
    unawaited(_pendingImages.save());
  }

  Future<void> _editIdentity(String? identityId) async {
    final saved = await showThreadIdentityEditor(
      context,
      widget.target.threadId,
      identityId: identityId,
      draft: identityId == null ? _newIdentityDraft : null,
    );
    if (!mounted || _closing) return;
    if (saved != null) {
      _identitySelection?.acceptSaved(saved, created: identityId == null);
    }
    await _identitySelection?.refresh();
  }

  Future<void> _openContentDrafts() async {
    if (_uploading) {
      await _pendingImages.save();
      return;
    }
    if (_closing || ref.read(sessionScopeProvider) != _openedSessionScope) {
      return;
    }
    if (!await _editorSession.flush()) return;
    if (!mounted) return;
    final state = ref.read(postComposerControllerProvider(widget.target));
    var restoredDisplays = _editorSession.mediaDisplays;
    var restoredAudios = _editorSession.mediaAudios;
    await showContentDraftsSheet(
      context: context,
      draftSessionKey: _contentDraftSessionKey,
      currentContent: state.content,
      onRestoreDisplays: (values) => restoredDisplays = values,
      onRestoreAudios: (values) => restoredAudios = values,
      onRestore: (content) {
        if (!mounted ||
            _closing ||
            ref.read(sessionScopeProvider) != _openedSessionScope) {
          return;
        }
        _editorSession.replaceMediaDisplays(restoredDisplays);
        _editorSession.replaceMediaAudios(restoredAudios);
        ref
            .read(postComposerControllerProvider(widget.target).notifier)
            .restoreContent(content);
        ref
            .read(
              contentDraftsControllerProvider(_contentDraftSessionKey).notifier,
            )
            .updateAutoSaveContent(content);
      },
    );
  }

  Future<void> _insertImage() async {
    await _diagnostics.upload(() async {
      final inputs = await pickAndCropEditorImages(
        context,
        ref,
        title: '裁剪正文图片',
      );
      if (!mounted ||
          _preparingClose ||
          _closing ||
          ref.read(sessionScopeProvider) != _openedSessionScope ||
          inputs == null) {
        return;
      }
      for (final input in inputs) {
        _pendingImages.add(input);
      }
    });
  }

  Future<void> _insertSticker(TextSelection selection) async {
    if (_closing || ref.read(sessionScopeProvider) != _openedSessionScope) {
      return;
    }
    final sticker = await showStickerPicker(context);
    if (!mounted) return;
    if (_closing ||
        ref.read(sessionScopeProvider) != _openedSessionScope ||
        sticker == null) {
      return;
    }
    _editorSession.insertSticker(
      selection: selection,
      assetId: sticker.asset.id,
      url: sticker.asset.url,
      display: sticker.asset.display,
    );
  }

  void _closeForSessionChange() {
    _closing = true;
    _pendingImages.pause();
    widget.onClose(null);
  }
}

String _placeholder(PostComposerKind kind) => switch (kind) {
  PostComposerKind.createFloor => '输入楼层正文…',
  PostComposerKind.createReply => '输入回复内容…',
  PostComposerKind.editPost => '编辑正文内容…',
  PostComposerKind.upsertBody => '输入子贴正文…',
};

String _submitLabel(PostComposerKind kind) => switch (kind) {
  PostComposerKind.createFloor => '发表楼层',
  PostComposerKind.createReply => '回复',
  PostComposerKind.editPost || PostComposerKind.upsertBody => '保存修改',
};

String? _requestDetail(ApiFailure? failure) {
  return wenyouFailureDetail(failure, treatAsWrite: true);
}
