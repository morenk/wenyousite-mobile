import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/core/widgets/writing_length_hint.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_compose_controller.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_compose_models.dart';

enum ThreadRemoteDraftAction { save, open }

enum ThreadComposeMetadataPanel { category, visibility, tags }

class ThreadComposeTitleField extends StatelessWidget {
  const ThreadComposeTitleField({
    required this.controller,
    required this.enabled,
    required this.singleLine,
    required this.headerMaxHeight,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool singleLine;
  final double headerMaxHeight;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    final caption = text.wenyouCaptionEmphasis;
    final captionHeight =
        MediaQuery.textScalerOf(context).scale(caption.fontSize!) *
        (caption.height ?? 1);
    // 高键盘下先让出说明行，保留标题、发布设置的点按空间和同一个输入焦点。
    final tight =
        headerMaxHeight <
        tokens.minimumTouchTarget * 2 + captionHeight + tokens.space4;
    const label = '主题标题';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Visibility(
          visible: !tight,
          child: ExcludeSemantics(
            child: Text(
              label,
              key: const Key('compose-title-label'),
              style: caption.copyWith(color: tokens.mutedText),
            ),
          ),
        ),
        Semantics(
          label: label,
          child: TextField(
            key: const Key('compose-title'),
            controller: controller,
            enabled: enabled,
            buildCounter: WritingLengthHint.title(controller, 100),
            maxLines: singleLine ? 1 : 3,
            minLines: 1,
            textInputAction: TextInputAction.next,
            style: tight ? text.wenyouSubsectionTitle : text.wenyouPageTitle,
            decoration: InputDecoration(
              hintText: '一句话说明这个主题',
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                vertical: tight ? 0 : tokens.space4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ThreadComposeMetadataBar extends StatelessWidget {
  const ThreadComposeMetadataBar({
    required this.category,
    required this.visibility,
    required this.tagCount,
    required this.activePanel,
    required this.enabled,
    required this.onPanelChanged,
    super.key,
  });

  final String? category;
  final ThreadComposeVisibility visibility;
  final int tagCount;
  final ThreadComposeMetadataPanel? activePanel;
  final bool enabled;
  final ValueChanged<ThreadComposeMetadataPanel> onPanelChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Container(
      key: const Key('compose-publish-settings'),
      constraints: BoxConstraints(minHeight: tokens.minimumTouchTarget),
      padding: EdgeInsets.symmetric(horizontal: tokens.space8),
      foregroundDecoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: tokens.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _MetadataButton(
              key: const Key('compose-category'),
              icon: WenyouIconIds.contentCategory,
              title: '分类',
              value: category ?? '未选择',
              label: category ?? '选分类',
              selected: activePanel == ThreadComposeMetadataPanel.category,
              enabled: enabled,
              onPressed: () =>
                  onPanelChanged(ThreadComposeMetadataPanel.category),
            ),
          ),
          Expanded(
            child: _MetadataButton(
              key: const Key('compose-visibility'),
              icon: visibility == ThreadComposeVisibility.private
                  ? WenyouIconIds.actionHide
                  : WenyouIconIds.actionShow,
              title: '可见性',
              value: visibility.label,
              label: visibility.label,
              selected: activePanel == ThreadComposeMetadataPanel.visibility,
              enabled: enabled,
              onPressed: () =>
                  onPanelChanged(ThreadComposeMetadataPanel.visibility),
            ),
          ),
          Expanded(
            child: _MetadataButton(
              key: const Key('compose-tag-count'),
              icon: WenyouIconIds.contentTag,
              title: '标签',
              value: tagCount == 0 ? '未添加' : '$tagCount 个',
              label: tagCount == 0 ? '加标签' : '标签 $tagCount',
              selected: activePanel == ThreadComposeMetadataPanel.tags,
              enabled: enabled,
              onPressed: () => onPanelChanged(ThreadComposeMetadataPanel.tags),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetadataButton extends StatelessWidget {
  const _MetadataButton({
    required this.icon,
    required this.title,
    required this.value,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onPressed,
    super.key,
  });

  final String icon;
  final String title;
  final String value;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final semanticLabel = '$title：$value';
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      onTap: enabled ? onPressed : null,
      excludeSemantics: true,
      label: semanticLabel,
      child: Tooltip(
        message: title,
        child: TextButton(
          onPressed: enabled ? onPressed : null,
          style: ButtonStyle(
            minimumSize: WidgetStatePropertyAll(
              Size.square(tokens.minimumTouchTarget),
            ),
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: tokens.space4),
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => selected && !states.contains(WidgetState.disabled)
                  ? tokens.accentedBackground
                  : Colors.transparent,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? tokens.mutedText
                  : selected
                  ? tokens.brandForeground
                  : tokens.text,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final style = Theme.of(context).textTheme.wenyouCompactTitle
                  .copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: !enabled
                        ? tokens.mutedText
                        : selected
                        ? tokens.brandForeground
                        : tokens.text,
                  );
              final width = TextPainter.computeWidth(
                text: TextSpan(text: label, style: style),
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
              );
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (width + tokens.space20 + tokens.space4 <=
                      constraints.maxWidth) ...[
                    WenyouIcon(icon, size: tokens.space20),
                    SizedBox(width: tokens.space4),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class ThreadComposeStatusArea extends StatelessWidget {
  const ThreadComposeStatusArea({
    required this.state,
    required this.documentIssues,
    required this.codecFailure,
    required this.operationFailure,
    required this.onRefreshBootstrap,
    super.key,
  });

  final ThreadComposeState state;
  final List<MarkdownCodecIssue> documentIssues;
  final String? codecFailure;
  final String? operationFailure;
  final VoidCallback onRefreshBootstrap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final banners = <Widget>[
      if (state.action == ThreadComposeAction.openRemoteDraft)
        const WenyouStatusBanner(message: '正在读取云端草稿…'),
      if (state.bootstrapLoading)
        const WenyouStatusBanner(message: '正在准备发布选项…'),
      if (state.bootstrapFailure != null)
        WenyouStatusBanner(
          message: state.bootstrapFailure!.userMessage,
          detail: wenyouFailureDetail(state.bootstrapFailure),
          tone: WenyouStatusTone.error,
          action: TextButton(
            onPressed: state.bootstrapLoading ? null : onRefreshBootstrap,
            child: const Text('重试'),
          ),
        ),
      if (documentIssues.isNotEmpty)
        WenyouStatusBanner(
          message: '正文中有 ${documentIssues.length} 处内容暂时无法编辑。',
          detail: '这些内容会原样保留。',
        ),
      if (codecFailure != null)
        WenyouStatusBanner(
          message: '当前格式组合暂时不能安全保存。',
          detail: codecFailure,
          tone: WenyouStatusTone.error,
        ),
      if (operationFailure != null)
        WenyouStatusBanner(
          message: operationFailure!,
          tone: WenyouStatusTone.error,
        ),
      if (state.actionFailure != null)
        WenyouStatusBanner(
          key: const Key('compose-action-failure'),
          message: UserFacingFailure.fromApi(state.actionFailure).message,
          detail: wenyouFailureDetail(state.actionFailure, treatAsWrite: true),
          tone: WenyouStatusTone.error,
        ),
    ];
    if (banners.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 120),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          tokens.space12,
          tokens.space8,
          tokens.space12,
          tokens.space4,
        ),
        child: Column(
          children: [
            for (var index = 0; index < banners.length; index++) ...[
              banners[index],
              if (index != banners.length - 1) SizedBox(height: tokens.space8),
            ],
          ],
        ),
      ),
    );
  }
}

bool hasMeaningfulThreadComposeContent(ThreadComposeState state) {
  return state.title.trim().isNotEmpty ||
      state.categorySlug != null ||
      state.tags.isNotEmpty ||
      MarkdownContent.hasVisibleContent(state.body) ||
      state.remoteDraft != null;
}

class ThreadComposeLoadFailure extends StatelessWidget {
  const ThreadComposeLoadFailure({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final ApiFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouPageBody(
      child: WenyouPanel(
        child: WenyouEmptyState(
          icon: WenyouIconIds.actionDisableEdit,
          title: '打开创作空间失败',
          message: failure?.userMessage ?? '请重试；原有本地数据不会被覆盖。',
          detail: wenyouFailureDetail(failure),
          action: FilledButton(onPressed: onRetry, child: const Text('重试')),
        ),
      ),
    );
  }
}

class ThreadComposeLocalSaveStatus extends StatelessWidget {
  const ThreadComposeLocalSaveStatus({required this.state, super.key});

  final ThreadComposeState state;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (state.localSnapshotStatus) {
      LocalSnapshotStatus.idle => (WenyouIconIds.actionEdit, '有未保存的修改'),
      LocalSnapshotStatus.saving => (WenyouIconIds.actionSync, '正在保存草稿…'),
      LocalSnapshotStatus.saved => (WenyouIconIds.statusSuccess, '草稿已保存'),
      LocalSnapshotStatus.failed => (WenyouIconIds.statusError, '保存失败，请先不要退出'),
    };
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          WenyouIcon(icon, size: 18),
          SizedBox(width: context.wenyouTokens.space8),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.wenyouCaption,
            ),
          ),
        ],
      ),
    );
  }
}
