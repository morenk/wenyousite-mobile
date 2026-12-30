import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/atomic_editor_clipboard.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_anchored_popover.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_atomic_text_editor.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_inline_composer_dock.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_pending_media.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_composer_support.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_media.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_notice.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_quote_link.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_sticker_feedback.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_text.dart';
import 'package:wenyousite_mobile/features/media/application/media_upload_task_controller.dart';
import 'package:wenyousite_mobile/features/media/domain/media_upload_models.dart';
import 'package:wenyousite_mobile/features/media/media_ui.dart';
import 'package:wenyousite_mobile/features/media/presentation/editor_image_selection.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/stickers/domain/sticker_models.dart';
import 'package:wenyousite_mobile/features/stickers/presentation/sticker_widgets.dart';

export 'direct_message_avatar.dart';

typedef DirectMessageReportCallback =
    Future<void> Function(BuildContext context, String messageId);

class DirectMessageComposer extends ConsumerStatefulWidget {
  const DirectMessageComposer({
    required this.onSend,
    this.disabled = false,
    this.submitLabel = '发送',
    this.placeholder = '输入消息…',
    this.requestHint,
    this.failure,
    this.failedDraft,
    this.onAbandonFailedDraft,
    this.optimistic = false,
    super.key,
  });

  final Future<bool> Function({
    String? content,
    String? mediaId,
    MediaUploadInput? mediaInput,
    String? stickerAssetId,
  })
  onSend;
  final bool disabled;
  final String submitLabel;
  final String placeholder;
  final String? requestHint;
  final ApiFailure? failure;
  final DirectMessageDraft? failedDraft;
  final VoidCallback? onAbandonFailedDraft;
  final bool optimistic;

  @override
  ConsumerState<DirectMessageComposer> createState() =>
      _DirectMessageComposerState();
}

class _DirectMessageComposerState extends ConsumerState<DirectMessageComposer> {
  late final WenyouAtomicTextController _controller;
  final Object _uploadTaskId = Object();
  MediaUploadInput? _selectedImage;
  UploadedEditorImage? _uploadedImage;
  ApiFailure? _localFailure;
  var _busy = false;
  var _restoreFocusAfterSticker = false;
  var _selectionBeforeSticker = const TextSelection.collapsed(offset: 0);

  bool get _disabled => widget.disabled || _busy;
  bool get _hasPayload =>
      normalizeDirectMessageContent(_controller.markdown).isNotEmpty ||
      _selectedImage != null;

  @override
  void initState() {
    super.initState();
    _controller = WenyouAtomicTextController(
      readStructuredClipboard: ref.read(atomicEditorClipboardReaderProvider),
      initialMarkdown: widget.failedDraft?.content ?? '',
      maximumMarkdownLength: directMessageMaxLength,
    );
    _controller.addListener(_handleEditorChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_handleEditorChanged);
    _controller.dispose();
    super.dispose();
  }

  void _handleEditorChanged() {
    if (!mounted) return;
    if (_localFailure != null) _localFailure = null;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final uploadState = ref.watch(
      mediaUploadTaskControllerProvider(_uploadTaskId),
    );
    final failure = _localFailure ?? widget.failure;
    final uploadLocked = uploadState.isBusy || uploadState.failure != null;
    final mediaQuery = MediaQuery.of(context);
    final stickerPopoverSize = Size(
      (mediaQuery.size.width - tokens.space16).clamp(280.0, 360.0),
      (mediaQuery.size.height -
              mediaQuery.viewPadding.top -
              mediaQuery.viewInsets.bottom -
              112)
          .clamp(220.0, 320.0),
    );
    final supporting = <Widget>[
      if (widget.requestHint != null) ...[
        DirectMessageComposerStatusLine(
          icon: WenyouIconIds.statusInfo,
          message: widget.requestHint!,
        ),
        SizedBox(height: tokens.space8),
      ],
      if (_selectedImage != null) ...[
        DirectMessageImagePreview(
          image: _selectedImage!,
          busy: uploadState.isActivelyWorking,
          failed: uploadState.failure != null,
          onFailureTap: () => _showImageFailureActions(uploadState),
          onRemove: uploadState.isBusy
              ? _removeImage
              : _disabled
              ? null
              : _removeImage,
        ),
        SizedBox(height: tokens.space8),
      ],
      if (failure != null) ...[
        DirectMessageComposerStatusLine(
          key: const Key('direct-message-composer-failure'),
          icon: WenyouIconIds.statusError,
          message: directMessageFailureText(failure),
          error: true,
          onRetry: widget.failedDraft == null || _busy
              ? null
              : _retryFailedDraft,
          onDismiss: widget.failedDraft == null
              ? () => setState(() => _localFailure = null)
              : _abandonFailedDraft,
          retryKey: const Key('direct-message-composer-retry'),
          dismissKey: const Key('direct-message-composer-abandon'),
        ),
        SizedBox(height: tokens.space8),
      ],
    ];
    return WenyouInlineComposerDock(
      editor: WenyouAtomicTextEditor(
        controller: _controller,
        editorKey: const Key('direct-message-composer-field'),
        placeholder: widget.placeholder,
        semanticLabel: widget.placeholder,
        enabled: !widget.disabled,
      ),
      dockKey: const Key('direct-message-composer-dock'),
      supporting: supporting,
      leadingActions: [
        IconButton(
          key: const Key('direct-message-composer-image'),
          onPressed: _disabled || _selectedImage != null || uploadState.isBusy
              ? null
              : _pickImage,
          tooltip: '添加图片',
          icon: const WenyouIcon(WenyouIconIds.actionAddImage),
        ),
      ],
      trailingActions: [
        if (ref.watch(stickersEnabledProvider))
          WenyouAnchoredPopover(
            size: stickerPopoverSize,
            placement: WenyouPopoverPlacement.above,
            alignment: WenyouPopoverAlignment.end,
            semanticLabel: '收藏表情选择器',
            anchorBuilder: (context, handle) => IconButton(
              key: const Key('direct-message-composer-sticker'),
              onPressed: _disabled
                  ? null
                  : () {
                      _restoreFocusAfterSticker =
                          _controller.focusNode.hasFocus;
                      _selectionBeforeSticker = _controller.selection;
                      handle.toggle();
                    },
              tooltip: handle.isOpen ? '收起表情' : '表情',
              icon: const WenyouIcon(WenyouIconIds.actionAddReaction),
            ),
            popoverBuilder: (context, close) => StickerPickerPanel(
              compact: true,
              onSelected: (sticker) {
                close();
                unawaited(_sendSticker(sticker));
              },
              onManage: () {
                close();
                if (_restoreFocusAfterSticker) {
                  _restoreFocus(_selectionBeforeSticker);
                }
                context.pushNamed('me-stickers');
              },
            ),
          ),
      ],
      submitAction: WenyouComposerSubmitButton(
        key: const Key('direct-message-composer-submit'),
        enabled: !_disabled && !uploadLocked && _hasPayload,
        loading: _busy,
        label: _busy ? '正在发送…' : widget.submitLabel,
        onPressed: () => _submit(),
      ),
    );
  }

  Future<void> _showImageFailureActions(MediaUploadTaskState state) async {
    final delayed = state.phase == MediaUploadTaskPhase.processingPending;
    final action = await showPendingImageActions(
      context,
      title: delayed ? '图片准备较久' : '图片未完成',
      retryLabel: delayed ? '继续等待' : '重试发送',
      removeLabel: '移除图片',
      detail: state.failure?.userMessage,
      canRetry: state.failure?.canRetry != false,
    );
    if (!mounted) return;
    if (action == PendingImageAction.retry) {
      await _retryImageUpload();
    } else if (action == PendingImageAction.remove) {
      _removeImage();
    }
  }

  Future<void> _pickImage() async {
    final shouldRestoreFocus = _controller.focusNode.hasFocus;
    final selection = _controller.selection;
    final inputs = await pickEditorImages(
      context,
      ref,
      purpose: MediaUploadPurpose.directMessage,
    );
    if (!mounted) return;
    if (inputs != null && inputs.isNotEmpty) {
      setState(() {
        _selectedImage = inputs.single;
        _uploadedImage = null;
        _localFailure = null;
      });
    }
    if (shouldRestoreFocus) _restoreFocus(selection);
  }

  Future<void> _retryImageUpload() async {
    await _submit(retryUpload: true);
  }

  void _removeImage() {
    ref.read(mediaUploadTaskControllerProvider(_uploadTaskId).notifier).reset();
    setState(() {
      _uploadedImage = null;
      _selectedImage = null;
      _localFailure = null;
    });
  }

  Future<void> _submit({bool retryUpload = false}) async {
    if (_busy || widget.disabled) return;
    if (!_controller.flush()) {
      setState(
        () => _localFailure = ApiFailure(
          userMessage: _controller.failure ?? '消息内容暂时无法发送，请重新编辑后再试。',
        ),
      );
      return;
    }
    final normalized = normalizeDirectMessageContent(_controller.markdown);
    final selection = _controller.selection;
    final shouldRestoreFocus = _controller.focusNode.hasFocus;
    final validation = validateDirectMessagePayload(
      content: normalized,
      mediaId: _selectedImage == null ? null : 'pending-local-media',
      stickerAssetId: null,
    );
    if (validation != null) {
      setState(() => _localFailure = ApiFailure(userMessage: validation));
      return;
    }
    if (widget.optimistic) {
      final mediaInput = _selectedImage;
      _controller.clear();
      setState(() {
        _selectedImage = null;
        _uploadedImage = null;
        _localFailure = null;
      });
      ref
          .read(mediaUploadTaskControllerProvider(_uploadTaskId).notifier)
          .reset();
      _controller.focusNode.requestFocus();
      unawaited(
        _dispatchOptimistic(
          content: normalized.isEmpty ? null : normalized,
          mediaInput: mediaInput,
          selection: selection,
          shouldRestoreFocus: shouldRestoreFocus,
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _localFailure = null;
    });
    try {
      final content = normalized.isEmpty ? null : normalized;
      if (_selectedImage != null && _uploadedImage == null) {
        final uploadController = ref.read(
          mediaUploadTaskControllerProvider(_uploadTaskId).notifier,
        );
        final image = retryUpload
            ? await uploadController.retryUpload()
            : await uploadController.uploadInput(_selectedImage!);
        if (!mounted || image == null) return;
        _uploadedImage = image;
      }
      final succeeded = await widget.onSend(
        content: content,
        mediaId: _uploadedImage?.mediaId,
      );
      if (!mounted) return;
      if (succeeded) {
        _controller.clear();
        _selectedImage = null;
        _uploadedImage = null;
        ref
            .read(mediaUploadTaskControllerProvider(_uploadTaskId).notifier)
            .reset();
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _localFailure = _asFailure(error, '消息发送失败，请重试。'));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _dispatchOptimistic({
    required String? content,
    required MediaUploadInput? mediaInput,
    required TextSelection selection,
    required bool shouldRestoreFocus,
  }) async {
    try {
      await widget.onSend(content: content, mediaInput: mediaInput);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _localFailure = _asFailure(error, '消息发送失败，请重试。');
        _restoreOptimisticText(content, selection);
      });
      if (shouldRestoreFocus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _restoreFocus(selection);
        });
      }
    }
  }

  void _restoreOptimisticText(String? content, TextSelection selection) {
    final failedText = content ?? '';
    if (failedText.isEmpty) return;
    final currentText = _controller.markdown;
    if (currentText.isEmpty) {
      _controller.applyMarkdown(
        failedText,
        selection: WenyouAtomicTextSelectionPlacement.end,
      );
      _controller.updateSelection(selection);
      return;
    }
    if (currentText != failedText) {
      _controller.applyMarkdown(
        '$failedText\n$currentText',
        selection: WenyouAtomicTextSelectionPlacement.end,
      );
    }
  }

  Future<void> _sendSticker(UserSticker sticker) async {
    final shouldRestoreFocus = _restoreFocusAfterSticker;
    final selection = _selectionBeforeSticker;
    if (widget.optimistic) {
      unawaited(
        widget
            .onSend(stickerAssetId: sticker.asset.id)
            .then((succeeded) async {
              if (succeeded) {
                await ref
                    .read(stickerCollectionControllerProvider.notifier)
                    .load();
              }
            })
            .catchError((_) {}),
      );
      if (shouldRestoreFocus) _restoreFocus(selection);
      return;
    }
    setState(() {
      _busy = true;
      _localFailure = null;
    });
    try {
      final succeeded = await widget.onSend(stickerAssetId: sticker.asset.id);
      if (succeeded) {
        await ref.read(stickerCollectionControllerProvider.notifier).load();
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _localFailure = _asFailure(error, '表情发送失败，请重试。'));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (shouldRestoreFocus) _restoreFocus(selection);
      }
    }
  }

  Future<void> _retryFailedDraft() async {
    final draft = widget.failedDraft;
    if (_busy || widget.disabled || draft == null) return;
    setState(() {
      _busy = true;
      _localFailure = null;
    });
    try {
      await widget.onSend(
        content: draft.content,
        mediaId: draft.mediaId,
        stickerAssetId: draft.stickerAssetId,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _restoreFocus(TextSelection selection) {
    final offset = selection.end.clamp(0, _controller.documentLength);
    _controller.updateSelection(TextSelection.collapsed(offset: offset));
    _controller.focusNode.requestFocus();
  }

  void _abandonFailedDraft() {
    widget.onAbandonFailedDraft?.call();
    setState(() {
      _localFailure = null;
    });
  }
}

enum _DirectMessageAction {
  reply,
  copy,
  select,
  saveSticker,
  recall,
  report,
  retry,
  abandon,
}

class DirectMessageBubble extends ConsumerStatefulWidget {
  const DirectMessageBubble({
    required this.message,
    required this.mine,
    required this.canRecall,
    required this.onRecall,
    this.onReply,
    this.onLocateQuote,
    this.highlighted = false,
    this.locating = false,
    this.hideIncomingRequestImage = false,
    this.isRecalling = false,
    this.isGroupEnd = true,
    this.failure,
    this.pendingMedia,
    this.onRetry,
    this.onAbandon,
    this.onReport,
    super.key,
  });

  final DirectMessage message;
  final bool mine;
  final bool hideIncomingRequestImage;
  final bool canRecall;
  final bool isRecalling;
  final bool isGroupEnd;
  final ApiFailure? failure;
  final PendingDirectMessageMedia? pendingMedia;
  final VoidCallback onRecall;
  final VoidCallback? onReply;
  final VoidCallback? onLocateQuote;
  final bool highlighted;
  final bool locating;
  final VoidCallback? onRetry;
  final VoidCallback? onAbandon;
  final DirectMessageReportCallback? onReport;

  @override
  ConsumerState<DirectMessageBubble> createState() =>
      _DirectMessageBubbleState();
}

class _DirectMessageBubbleState extends ConsumerState<DirectMessageBubble> {
  late bool _imageRevealed;

  @override
  void initState() {
    super.initState();
    _imageRevealed = !widget.hideIncomingRequestImage;
  }

  @override
  void didUpdateWidget(covariant DirectMessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hideIncomingRequestImage &&
        !widget.hideIncomingRequestImage) {
      _imageRevealed = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final media = widget.message.media;
    final stickersEnabled = ref.watch(stickersEnabledProvider);
    final authenticated = ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    final stickerBusy = media == null || !stickersEnabled
        ? false
        : ref.watch(
            stickerCollectionControllerProvider.select((state) => state.isBusy),
          );
    final pureMedia =
        widget.message.replyTo == null &&
        widget.message.content == null &&
        (media != null ||
            widget.pendingMedia != null ||
            widget.message.localDraft != null);
    final sending =
        widget.message.deliveryState == DirectMessageDeliveryState.sending;
    final failed = widget.message.canRetryDelivery;
    final failureText = widget.failure == null
        ? null
        : directMessageFailureText(widget.failure!);
    final processing =
        widget.message.deliveryState ==
        DirectMessageDeliveryState.processingPending;
    final canSaveSticker =
        stickersEnabled && authenticated && media != null && _imageRevealed;
    final canReport =
        widget.onReport != null &&
        !widget.mine &&
        !widget.message.isRecalled &&
        widget.message.deliveryState == DirectMessageDeliveryState.sent;
    final semanticActions = <CustomSemanticsAction, VoidCallback>{
      const CustomSemanticsAction(label: '引用回复'): ?widget.onReply,
      if (!widget.message.isRecalled && widget.message.content != null) ...{
        const CustomSemanticsAction(label: '复制消息'): _copyMessage,
        const CustomSemanticsAction(label: '展开并选择文字'): _expandMessage,
      },
      if (!widget.message.isRecalled && canSaveSticker && !stickerBusy)
        const CustomSemanticsAction(label: '收藏表情'): _saveSticker,
      if (!widget.message.isRecalled && widget.canRecall && !widget.isRecalling)
        const CustomSemanticsAction(label: '撤回消息'): widget.onRecall,
      if (canReport) const CustomSemanticsAction(label: '举报消息'): _reportMessage,
      if (failed && widget.onRetry != null)
        CustomSemanticsAction(label: processing ? '继续查询图片' : '重试发送'):
            widget.onRetry!,
      if (failed && widget.onAbandon != null)
        const CustomSemanticsAction(label: '删除失败消息'): widget.onAbandon!,
    };
    final popoverActions = <WenyouPopoverAction<_DirectMessageAction>>[
      if (widget.onReply != null)
        WenyouPopoverAction(
          value: _DirectMessageAction.reply,
          icon: WenyouIconIds.actionReply,
          label: '引用',
          semanticsLabel: '引用回复',
          key: ValueKey('direct-message-reply-${widget.message.id}'),
        ),
      if (!widget.message.isRecalled && widget.message.content != null) ...[
        WenyouPopoverAction(
          value: _DirectMessageAction.copy,
          icon: WenyouIconIds.actionCopy,
          label: '复制',
          semanticsLabel: '复制消息',
          key: ValueKey('direct-message-copy-${widget.message.id}'),
        ),
        WenyouPopoverAction(
          value: _DirectMessageAction.select,
          icon: WenyouIconIds.actionFullscreen,
          label: '选字',
          semanticsLabel: '展开并选择文字',
          key: ValueKey('direct-message-select-${widget.message.id}'),
        ),
      ],
      if (!widget.message.isRecalled && canSaveSticker)
        WenyouPopoverAction(
          value: _DirectMessageAction.saveSticker,
          icon: WenyouIconIds.actionAddReaction,
          label: stickerBusy ? '处理中' : '收藏',
          semanticsLabel: '收藏表情',
          enabled: !stickerBusy,
          loading: stickerBusy,
          key: ValueKey('direct-message-save-sticker-${widget.message.id}'),
        ),
      if (!widget.message.isRecalled && widget.canRecall)
        WenyouPopoverAction(
          value: _DirectMessageAction.recall,
          icon: WenyouIconIds.actionUndo,
          label: widget.isRecalling ? '撤回中' : '撤回',
          semanticsLabel: '撤回消息',
          enabled: !widget.isRecalling,
          loading: widget.isRecalling,
          key: ValueKey('direct-message-recall-${widget.message.id}'),
        ),
      if (canReport)
        WenyouPopoverAction(
          value: _DirectMessageAction.report,
          icon: WenyouIconIds.actionReport,
          label: '举报',
          semanticsLabel: '举报消息',
          tone: WenyouPopoverActionTone.destructive,
          key: ValueKey('direct-message-report-${widget.message.id}'),
        ),
      if (failed && widget.onRetry != null)
        WenyouPopoverAction(
          value: _DirectMessageAction.retry,
          icon: WenyouIconIds.actionRefresh,
          label: processing ? '继续查询' : '重试',
          semanticsLabel: processing ? '继续查询图片' : '重新发送消息',
          key: ValueKey('direct-message-retry-${widget.message.id}'),
        ),
      if (failed && widget.onAbandon != null)
        WenyouPopoverAction(
          value: _DirectMessageAction.abandon,
          icon: WenyouIconIds.actionDelete,
          label: '删除',
          semanticsLabel: '删除失败消息',
          tone: WenyouPopoverActionTone.destructive,
          key: ValueKey('direct-message-abandon-${widget.message.id}'),
        ),
    ];
    final maxWidth = MediaQuery.sizeOf(context).width >= 600
        ? 420.0
        : widget.mine && (sending || failed)
        ? MediaQuery.sizeOf(context).width * 0.68
        : MediaQuery.sizeOf(context).width * 0.8;
    Widget buildBubble(VoidCallback? openActions) {
      return Semantics(
        onLongPress: openActions,
        onLongPressHint: openActions == null ? null : '打开消息操作',
        customSemanticsActions: semanticActions,
        child: Align(
          alignment: widget.mine ? Alignment.centerRight : Alignment.centerLeft,
          heightFactor: 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (widget.mine &&
                  widget.pendingMedia == null &&
                  (sending || failed)) ...[
                if (sending)
                  Semantics(
                    label: '消息发送中',
                    liveRegion: true,
                    child: const Padding(
                      padding: EdgeInsets.only(right: 6, bottom: 8),
                      child: SizedBox.square(
                        dimension: 14,
                        child: WenyouCircularProgressIndicator(
                          strokeWidth: 1.5,
                        ),
                      ),
                    ),
                  )
                else if (!processing && widget.onRetry != null)
                  Flexible(
                    child: Tooltip(
                      message: failureText == null
                          ? '重试发送'
                          : '$failureText 点按重试发送',
                      child: TextButton(
                        key: ValueKey(
                          'direct-message-delivery-failed-${widget.message.id}',
                        ),
                        onPressed: widget.onRetry,
                        style: TextButton.styleFrom(
                          minimumSize: Size.square(tokens.minimumTouchTarget),
                          padding: EdgeInsets.symmetric(
                            horizontal: tokens.space8,
                          ),
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
                        child: const Text('重试'),
                      ),
                    ),
                  )
                else
                  IconButton(
                    key: ValueKey(
                      'direct-message-delivery-failed-${widget.message.id}',
                    ),
                    onPressed: openActions,
                    tooltip: processing
                        ? '图片处理中，点按继续查询'
                        : failureText ?? '发送失败，点按处理',
                    visualDensity: VisualDensity.compact,
                    icon: WenyouIcon(
                      processing
                          ? WenyouIconIds.actionRefresh
                          : WenyouIconIds.statusError,
                      color: processing
                          ? tokens.mutedText
                          : Theme.of(context).colorScheme.error,
                      size: 20,
                    ),
                  ),
              ],
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: GestureDetector(
                  key: ValueKey('direct-message-actions-${widget.message.id}'),
                  behavior: HitTestBehavior.opaque,
                  onLongPress: openActions,
                  child: DecoratedBox(
                    key: ValueKey(
                      'direct-message-surface-${widget.message.id}',
                    ),
                    decoration: BoxDecoration(
                      boxShadow: widget.highlighted
                          ? [
                              BoxShadow(
                                color: tokens.brandForeground.withValues(
                                  alpha: 0.45,
                                ),
                                spreadRadius: tokens.space4,
                              ),
                            ]
                          : null,
                      color: pureMedia
                          ? Colors.transparent
                          : widget.mine
                          ? tokens.brandSurface
                          : tokens.softPanel,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(tokens.radiusCompact),
                        topRight: Radius.circular(tokens.radiusCompact),
                        bottomLeft: Radius.circular(
                          !widget.isGroupEnd || widget.mine
                              ? tokens.radiusCompact
                              : tokens.space4,
                        ),
                        bottomRight: Radius.circular(
                          !widget.isGroupEnd || !widget.mine
                              ? tokens.radiusCompact
                              : tokens.space4,
                        ),
                      ),
                    ),
                    child: Padding(
                      key: ValueKey(
                        'direct-message-content-padding-${widget.message.id}',
                      ),
                      padding: pureMedia
                          ? EdgeInsets.zero
                          : EdgeInsets.symmetric(
                              horizontal: tokens.space12,
                              vertical: tokens.space8,
                            ),
                      child: widget.message.isRecalled
                          ? Text(
                              widget.mine ? '你撤回了一条消息' : '对方撤回了一条消息',
                              style: Theme.of(context)
                                  .textTheme
                                  .wenyouCompactBody
                                  .copyWith(
                                    color: widget.mine
                                        ? tokens.onBrandSurface.withValues(
                                            alpha: 0.82,
                                          )
                                        : tokens.mutedText,
                                  ),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (widget.message.replyTo
                                    case final quote?) ...[
                                  DirectMessageQuoteLink(
                                    key: ValueKey(
                                      'direct-message-quote-${widget.message.id}',
                                    ),
                                    quote: quote,
                                    mine: widget.mine,
                                    locating: widget.locating,
                                    onLocate: widget.onLocateQuote,
                                  ),
                                  SizedBox(height: tokens.space4),
                                ],
                                if (widget.message.content != null)
                                  DirectMessageText(
                                    content: widget.message.content!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .wenyouBody
                                        .copyWith(
                                          color: widget.mine
                                              ? tokens.onBrandSurface
                                              : tokens.text,
                                        ),
                                    onLongPress: openActions,
                                    onExpand: _expandMessage,
                                  ),
                                if (media != null) ...[
                                  if (widget.message.content != null)
                                    SizedBox(height: tokens.space8),
                                  if (!_imageRevealed)
                                    OutlinedButton.icon(
                                      key: ValueKey(
                                        'direct-message-reveal-${widget.message.id}',
                                      ),
                                      onPressed: () =>
                                          setState(() => _imageRevealed = true),
                                      icon: const WenyouIcon(
                                        WenyouIconIds.actionImage,
                                      ),
                                      label: const Text('点击查看陌生人图片'),
                                    )
                                  else
                                    DirectMessageImage(
                                      media: media,
                                      onAddToStickers: canSaveSticker
                                          ? _importMessageSticker
                                          : null,
                                    ),
                                ],
                                if (widget.pendingMedia != null) ...[
                                  if (widget.message.content != null)
                                    SizedBox(height: tokens.space8),
                                  DirectMessagePendingImage(
                                    input: widget.pendingMedia!.input,
                                    sending: sending,
                                    failed: failed || processing,
                                    onFailureTap: () async {
                                      final action =
                                          await showPendingImageActions(
                                            context,
                                            title: processing
                                                ? '图片准备较久'
                                                : '图片消息未完成',
                                            retryLabel: processing
                                                ? '继续等待'
                                                : '重试发送',
                                            removeLabel: '删除这条未发出的消息',
                                            detail: failureText,
                                            canRetry: widget.onRetry != null,
                                          );
                                      if (!context.mounted) return;
                                      if (action == PendingImageAction.retry) {
                                        widget.onRetry?.call();
                                      } else if (action ==
                                          PendingImageAction.remove) {
                                        widget.onAbandon?.call();
                                      }
                                    },
                                  ),
                                ],
                                if (media == null &&
                                    widget.pendingMedia == null &&
                                    widget.message.content == null &&
                                    widget.message.localDraft != null)
                                  DirectMessageOptimisticMediaPlaceholder(
                                    isSticker:
                                        widget
                                            .message
                                            .localDraft!
                                            .stickerAssetId !=
                                        null,
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (popoverActions.isEmpty) return buildBubble(null);
    return WenyouAnchoredActionBubble<_DirectMessageAction>(
      actions: popoverActions,
      placement: WenyouPopoverPlacement.above,
      alignment: widget.mine
          ? WenyouPopoverAlignment.end
          : WenyouPopoverAlignment.start,
      semanticLabel: '消息操作',
      onSelected: _handleAction,
      anchorBuilder: (context, handle) =>
          buildBubble(Feedback.wrapForLongPress(handle.open, context)),
    );
  }

  void _handleAction(_DirectMessageAction action) {
    switch (action) {
      case _DirectMessageAction.reply:
        widget.onReply?.call();
      case _DirectMessageAction.copy:
        unawaited(_copyMessage());
      case _DirectMessageAction.select:
        _expandMessage();
      case _DirectMessageAction.saveSticker:
        unawaited(_saveSticker());
      case _DirectMessageAction.recall:
        widget.onRecall();
      case _DirectMessageAction.report:
        unawaited(_reportMessage());
      case _DirectMessageAction.retry:
        widget.onRetry?.call();
      case _DirectMessageAction.abandon:
        widget.onAbandon?.call();
    }
  }

  void _expandMessage() {
    if (!mounted ||
        widget.message.isRecalled ||
        widget.message.content == null) {
      return;
    }
    unawaited(showDirectMessageText(context, ref, widget.message));
  }

  Future<void> _copyMessage() async {
    final content = widget.message.content;
    if (!mounted || widget.message.isRecalled || content == null) return;
    final copied = await copyDirectMessageText(content);
    if (!mounted) return;
    showDirectMessageNotice(
      context,
      copied ? '已复制' : '复制失败，请重试。',
      tone: copied ? WenyouSnackBarTone.success : WenyouSnackBarTone.error,
    );
  }

  Future<void> _reportMessage() async {
    final onReport = widget.onReport;
    if (onReport == null) return;
    await onReport(context, widget.message.id);
  }

  Future<void> _saveSticker() =>
      saveDirectMessageStickerWithFeedback(context, ref, widget.message.id);

  Future<String> _importMessageSticker() => ref
      .read(stickerCollectionControllerProvider.notifier)
      .importSourceForFeedback(StickerDirectMessageSource(widget.message.id));
}

ApiFailure _asFailure(Object error, String fallback) {
  return mapApplicationFailure(error, fallback);
}
