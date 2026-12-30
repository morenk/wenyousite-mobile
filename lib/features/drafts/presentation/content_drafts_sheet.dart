import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/media/media_audio.dart';
import 'package:wenyousite_mobile/core/media/media_display.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_time_text.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/drafts/application/content_drafts_controller.dart';
import 'package:wenyousite_mobile/features/drafts/domain/content_draft_models.dart';

Future<void> showContentDraftsSheet({
  required BuildContext context,
  required Object draftSessionKey,
  required String currentContent,
  required ValueChanged<String> onRestore,
  ValueChanged<Map<String, MediaDisplay>>? onRestoreDisplays,
  ValueChanged<Map<String, MediaAudio>>? onRestoreAudios,
}) {
  return showWenyouSheet<void>(
    context: context,
    builder: (context) => ContentDraftsSheet(
      draftSessionKey: draftSessionKey,
      currentContent: currentContent,
      onRestore: onRestore,
      onRestoreDisplays: onRestoreDisplays,
      onRestoreAudios: onRestoreAudios,
    ),
  );
}

class ContentDraftsSheet extends ConsumerStatefulWidget {
  const ContentDraftsSheet({
    required this.draftSessionKey,
    required this.currentContent,
    required this.onRestore,
    this.onRestoreDisplays,
    this.onRestoreAudios,
    super.key,
  });

  final Object draftSessionKey;
  final String currentContent;
  final ValueChanged<String> onRestore;
  final ValueChanged<Map<String, MediaDisplay>>? onRestoreDisplays;
  final ValueChanged<Map<String, MediaAudio>>? onRestoreAudios;

  @override
  ConsumerState<ContentDraftsSheet> createState() => _ContentDraftsSheetState();
}

class _ContentDraftsSheetState extends ConsumerState<ContentDraftsSheet> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref
          .read(
            contentDraftsControllerProvider(widget.draftSessionKey).notifier,
          )
          .load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = contentDraftsControllerProvider(widget.draftSessionKey);
    final state = ref.watch(provider);
    ref.listen(provider.select((value) => value.successMessage), (
      previous,
      next,
    ) {
      if (next != null && next != previous) {
        showWenyouSnackBar(context, next, tone: WenyouSnackBarTone.success);
      }
    });
    final controller = ref.read(provider.notifier);
    return WenyouSheetBody(
      title: '正文草稿',
      scrollKey: const Key('content-drafts-list'),
      actions: [
        if (state.phase == ContentDraftsPhase.ready)
          Text(
            '${state.usage.usedSlots}/${state.usage.maxSlots}',
            semanticsLabel:
                '已用 ${state.usage.usedSlots} 个草稿位，共 ${state.usage.maxSlots} 个',
            style: Theme.of(context).textTheme.wenyouCaption.copyWith(
              color: context.wenyouTokens.mutedText,
            ),
          ),
      ],
      slivers: [
        switch (state.phase) {
          ContentDraftsPhase.loading => const SliverToBoxAdapter(
            child: WenyouListSkeleton(label: '正在加载正文草稿', showAvatar: false),
          ),
          ContentDraftsPhase.failed => SliverToBoxAdapter(
            child: _LoadFailure(state: state, onRetry: controller.load),
          ),
          ContentDraftsPhase.ready => _ReadyDrafts(
            draftSessionKey: widget.draftSessionKey,
            state: state,
            currentContent: widget.currentContent,
            onRestore: widget.onRestore,
            onRestoreDisplays: widget.onRestoreDisplays,
            onRestoreAudios: widget.onRestoreAudios,
          ),
        },
      ],
    );
  }
}

class _ReadyDrafts extends ConsumerWidget {
  const _ReadyDrafts({
    required this.draftSessionKey,
    required this.state,
    required this.currentContent,
    required this.onRestore,
    this.onRestoreDisplays,
    this.onRestoreAudios,
  });

  final Object draftSessionKey;
  final ContentDraftsState state;
  final String currentContent;
  final ValueChanged<String> onRestore;
  final ValueChanged<Map<String, MediaDisplay>>? onRestoreDisplays;
  final ValueChanged<Map<String, MediaAudio>>? onRestoreAudios;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    final controller = ref.read(
      contentDraftsControllerProvider(draftSessionKey).notifier,
    );
    final canSave =
        MarkdownContent.hasVisibleContent(currentContent) &&
        currentContent.runes.length <= 10000;
    final description = _autoSaveDescription(state);
    return SliverList.list(
      children: [
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.start,
          spacing: tokens.space4,
          children: [
            Row(
              key: const Key('content-drafts-auto-save'),
              mainAxisSize: MainAxisSize.min,
              children: [
                _AutoSaveSwitch(
                  value: state.autoSaveEnabled,
                  enabled:
                      !state.isBusy && state.phase == ContentDraftsPhase.ready,
                  onChanged: (enabled) =>
                      _toggleAutoSave(context, controller, enabled: enabled),
                ),
                SizedBox(width: tokens.space4),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          '自动保存到草稿 1',
                          style: Theme.of(context)
                              .textTheme
                              .wenyouCaptionEmphasis
                              .copyWith(color: tokens.text),
                        ),
                      ),
                      if (description != null)
                        Text(
                          description,
                          style: Theme.of(context).textTheme.wenyouCaption
                              .copyWith(color: tokens.mutedText),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            WenyouAsyncButton(
              key: const Key('content-drafts-quick-save'),
              label: state.usage.isFull ? '草稿位已满' : '保存到空闲位',
              variant: WenyouAsyncButtonVariant.outlined,
              dense: true,
              isLoading: state.pendingSlot == 0,
              onPressed: !canSave || state.isBusy || state.usage.isFull
                  ? null
                  : () => controller.saveToNextSlot(currentContent),
              icon: state.usage.isFull ? null : WenyouIconIds.actionSave,
            ),
          ],
        ),
        // 同一笔覆盖失败也可能停用自动保存，保留带重试入口的那条提示。
        if (state.autoSaveFailure != null &&
            !identical(state.autoSaveFailure, state.actionFailure)) ...[
          SizedBox(height: tokens.space12),
          WenyouFailureBanner(
            key: const Key('content-drafts-auto-save-failure'),
            failure: state.autoSaveFailure!,
          ),
        ],
        SizedBox(height: tokens.space12),
        if (state.actionFailure != null) ...[
          WenyouFailureBanner(
            key: const Key('content-drafts-action-failure'),
            failure: state.actionFailure!,
            action: state.conflict == null
                ? null
                : TextButton.icon(
                    key: const Key('content-drafts-retry-conflict'),
                    onPressed: state.isBusy
                        ? null
                        : () => _confirmConflictRetry(context, controller),
                    icon: const WenyouIcon(WenyouIconIds.actionSync),
                    label: const Text('覆盖最新版'),
                  ),
          ),
          SizedBox(height: tokens.space12),
        ],
        for (var slot = 1; slot <= state.usage.maxSlots; slot++) ...[
          _DraftSlotCard(
            draftSessionKey: draftSessionKey,
            slot: slot,
            draft: state.draftAt(slot),
            currentContent: currentContent,
            canSave: canSave,
            state: state,
            onRestore: onRestore,
            onRestoreDisplays: onRestoreDisplays,
            onRestoreAudios: onRestoreAudios,
          ),
          if (slot != state.usage.maxSlots) SizedBox(height: tokens.space8),
        ],
      ],
    );
  }

  Future<void> _toggleAutoSave(
    BuildContext context,
    ContentDraftsController controller, {
    required bool enabled,
  }) async {
    if (!enabled) {
      controller.disableAutoSave();
      return;
    }
    if (!await controller.refreshForAutoSave() || !context.mounted) return;
    final slotOne = controller.draftAt(1);
    if (slotOne != null) {
      final confirmed = await showWenyouConfirmationDialog(
        context: context,
        useRootNavigator: false,
        title: '开启自动保存？',
        message: controller.willRetryAutoSave(currentContent)
            ? '将用当前正文覆盖草稿 1。'
            : '修改正文时将自动覆盖草稿 1。',
        confirmLabel: '开启',
      );
      if (!confirmed || !context.mounted) return;
    }
    controller.enableAutoSave(currentContent);
  }

  Future<void> _confirmConflictRetry(
    BuildContext context,
    ContentDraftsController controller,
  ) async {
    final conflict = state.conflict;
    if (conflict == null) return;
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      useRootNavigator: false,
      title: '覆盖草稿位 ${conflict.latest.slot} 的最新版？',
      message: '将用当前正文覆盖其他设备的修改。',
      cancelLabel: '保留云端',
      confirmLabel: '仍然覆盖',
    );
    if (confirmed) await controller.retryConflict();
  }
}

class _AutoSaveSwitch extends StatelessWidget {
  const _AutoSaveSwitch({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '自动保存到草稿位 1',
      child: Switch(
        key: const Key('content-drafts-auto-save-switch'),
        value: value,
        onChanged: enabled ? onChanged : null,
      ),
    );
  }
}

class _DraftSlotCard extends ConsumerWidget {
  const _DraftSlotCard({
    required this.draftSessionKey,
    required this.slot,
    required this.draft,
    required this.currentContent,
    required this.canSave,
    required this.state,
    required this.onRestore,
    this.onRestoreDisplays,
    this.onRestoreAudios,
  });

  final Object draftSessionKey;
  final int slot;
  final ContentDraft? draft;
  final String currentContent;
  final bool canSave;
  final ContentDraftsState state;
  final ValueChanged<String> onRestore;
  final ValueChanged<Map<String, MediaDisplay>>? onRestoreDisplays;
  final ValueChanged<Map<String, MediaAudio>>? onRestoreAudios;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    final item = draft;

    return WenyouPanel(
      key: Key('content-draft-slot-$slot'),
      padding: EdgeInsets.zero,
      child: Row(
        crossAxisAlignment: item == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.space8,
              vertical: item == null ? 0 : tokens.space12,
            ),
            child: Text(
              slot.toString().padLeft(2, '0'),
              semanticsLabel: '草稿位 $slot',
              style: text.wenyouRowTitle.copyWith(
                color: item == null ? tokens.mutedText : tokens.brandForeground,
              ),
            ),
          ),
          Expanded(
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.space8,
                vertical: tokens.space4,
              ),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: tokens.border)),
              ),
              child: item == null
                  ? _emptySlot(context, ref)
                  : _savedSlot(context, ref, item),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptySlot(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    return OverflowBar(
      alignment: MainAxisAlignment.spaceBetween,
      overflowAlignment: OverflowBarAlignment.start,
      spacing: tokens.space4,
      children: [
        Text(
          '空闲',
          style: Theme.of(
            context,
          ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText),
        ),
        WenyouAsyncButton(
          key: Key('content-draft-save-$slot'),
          label: '保存正文',
          semanticLabel: '保存当前正文到草稿位 $slot',
          dense: true,
          isLoading: state.pendingSlot == slot,
          onPressed: !canSave || state.isBusy
              ? null
              : () => ref
                    .read(
                      contentDraftsControllerProvider(draftSessionKey).notifier,
                    )
                    .createAtSlot(currentContent, slot),
          variant: WenyouAsyncButtonVariant.text,
        ),
      ],
    );
  }

  Widget _savedSlot(BuildContext context, WidgetRef ref, ContentDraft item) {
    final tokens = context.wenyouTokens;
    final caption = Theme.of(
      context,
    ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText);
    final images = MarkdownDeltaCodec.decode(item.content, imageAlignment: true)
        .delta
        .operations
        .where((op) {
          final data = op.data;
          return data is Map && data.containsKey(MarkdownDeltaCodec.imageEmbed);
        })
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: tokens.space4),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: tokens.space8,
          children: [
            Text(
              '${item.content.runes.length} 字 · $images 张图片',
              style: caption,
            ),
            WenyouTimeText(
              value: item.updatedAt,
              semanticsPrefix: '更新于 ',
              style: caption,
            ),
          ],
        ),
        SizedBox(height: tokens.space4),
        Text(
          MarkdownContent.toPlainTextPreview(
            item.content,
            maxLength: 100,
          ).ifEmpty('暂无文字预览'),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        SizedBox(height: tokens.space4),
        _actions(context, ref, item),
      ],
    );
  }

  Widget _actions(BuildContext context, WidgetRef ref, ContentDraft item) {
    final tokens = context.wenyouTokens;
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: tokens.space4,
            children: [
              WenyouAsyncButton(
                key: Key('content-draft-restore-$slot'),
                label: '恢复',
                semanticLabel: '恢复草稿位 $slot',
                variant: WenyouAsyncButtonVariant.outlined,
                dense: true,
                onPressed: state.isBusy
                    ? null
                    : () => _restore(context, ref, item),
              ),
              WenyouAsyncButton(
                key: Key('content-draft-overwrite-$slot'),
                label: '覆盖',
                semanticLabel: '覆盖草稿位 $slot',
                variant: WenyouAsyncButtonVariant.text,
                dense: true,
                onPressed: !canSave || state.isBusy
                    ? null
                    : () => _overwrite(context, ref, item),
              ),
            ],
          ),
        ),
        SizedBox(width: tokens.space8),
        if (state.pendingSlot == slot)
          SizedBox.square(
            dimension: tokens.minimumTouchTarget,
            child: const Center(
              child: SizedBox.square(
                dimension: 18,
                child: WenyouCircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else
          WenyouAsyncIconButton(
            key: Key('content-draft-delete-$slot'),
            label: '删除草稿位 $slot',
            icon: WenyouIconIds.actionDelete,
            tone: WenyouAsyncButtonTone.destructive,
            onPressed: state.isBusy ? null : () => _delete(context, ref, item),
          ),
      ],
    );
  }

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    ContentDraft item,
  ) async {
    final controller = ref.read(
      contentDraftsControllerProvider(draftSessionKey).notifier,
    );
    final fresh = await controller.fetchFreshForRestore(item.id);
    if (fresh == null || !context.mounted) return;
    final needsConfirmation =
        MarkdownContent.hasVisibleContent(currentContent) &&
        currentContent != fresh.content;
    if (needsConfirmation) {
      final confirmed = await showWenyouConfirmationDialog(
        context: context,
        useRootNavigator: false,
        title: '恢复草稿 ${fresh.slot}？',
        message: '仅替换正文。',
        confirmLabel: '覆盖并恢复',
      );
      if (!confirmed || !context.mounted) return;
    }
    onRestoreDisplays?.call(fresh.mediaDisplays);
    onRestoreAudios?.call(fresh.mediaAudios);
    onRestore(fresh.content);
    controller.acceptRestoredDraft(fresh);
    Navigator.pop(context);
  }

  Future<void> _overwrite(
    BuildContext context,
    WidgetRef ref,
    ContentDraft item,
  ) async {
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      useRootNavigator: false,
      title: '覆盖草稿 ${item.slot}？',
      message: '将用当前正文替换此草稿。',
      confirmLabel: '确认覆盖',
    );
    if (confirmed) {
      await ref
          .read(contentDraftsControllerProvider(draftSessionKey).notifier)
          .overwrite(item, currentContent);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ContentDraft item,
  ) async {
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      useRootNavigator: false,
      title: '删除草稿 ${item.slot}？',
      message: item.slot == 1 && state.autoSaveEnabled
          ? '删除后无法恢复，并将关闭自动保存。当前正文不变。'
          : '删除后无法恢复。当前正文不变。',
      confirmLabel: '删除',
      tone: WenyouConfirmationTone.destructive,
    );
    if (confirmed) {
      await ref
          .read(contentDraftsControllerProvider(draftSessionKey).notifier)
          .remove(item);
    }
  }
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.state, required this.onRetry});

  final ContentDraftsState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.wenyouTokens.space24),
        child: WenyouEmptyState(
          icon: WenyouIconIds.statusOffline,
          title: '正文草稿加载失败',
          message: state.failure?.userMessage ?? '请稍后重试。',
          detail: wenyouFailureDetail(state.failure),
          action: FilledButton(onPressed: onRetry, child: const Text('重试')),
        ),
      ),
    );
  }
}

String? _autoSaveDescription(ContentDraftsState state) {
  return switch (state.autoSaveStatus) {
    ContentDraftAutoSaveStatus.idle => null,
    ContentDraftAutoSaveStatus.waiting => '等待保存修改',
    ContentDraftAutoSaveStatus.saving => '正在保存…',
    ContentDraftAutoSaveStatus.saved => '已自动保存',
    ContentDraftAutoSaveStatus.error => '已暂停，请重新开启',
  };
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}
