import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/features/posts/application/post_identity_selection.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_reply_context.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_models.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_widgets.dart';

class PostIdentityComposerBar extends StatefulWidget {
  const PostIdentityComposerBar({
    required this.selection,
    required this.locked,
    required this.onSettings,
    super.key,
  });
  final PostIdentitySelection selection;
  final bool locked;
  final ValueChanged<String?> onSettings;

  @override
  State<PostIdentityComposerBar> createState() =>
      _PostIdentityComposerBarState();
}

class _PostIdentityComposerBarState extends State<PostIdentityComposerBar> {
  Timer? _feedback;
  PostIdentitySelection get selection => widget.selection;
  bool get locked => widget.locked;

  @override
  void dispose() {
    _feedback?.cancel();
    super.dispose();
  }

  void _select(String? id) {
    if (locked || selection.loading || selection.identityId == id) return;
    selection.select(
      id == null ? PostIdentityMode.account : PostIdentityMode.rp,
      id: id,
    );
    if (selection.identityId != id) return;
    // 回复弹层覆盖外层 Scaffold，反馈放在身份名旁，不遮挡正文和键盘。
    _feedback?.cancel();
    setState(() {
      _feedback = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _feedback = null);
      });
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: selection,
    builder: (context, _) {
      if (!selection.showComposerBar) return const SizedBox.shrink();
      final identity = selection.identity;
      final tokens = context.wenyouTokens;
      final enabled = !locked && !selection.loading;
      if (identity == null) {
        // 双行回复标题已经标注“我的身份”，窄屏内避免把加载提示挤成多行。
        if (PostReplyContext.of(context)?.destination != null) {
          return SizedBox(
            height: tokens.minimumTouchTarget,
            child: selection.failure == null
                ? Center(
                    child: Semantics(
                      label: '正在读取发表身份',
                      child: const WenyouLinearProgressIndicator(),
                    ),
                  )
                : TextButton(
                    onPressed: enabled ? selection.refresh : null,
                    child: const Text('失败，重试'),
                  ),
          );
        }
        return Padding(
          padding: EdgeInsets.all(tokens.space12),
          child: WenyouStatusBanner(
            message: selection.failure == null ? '正在读取发表身份…' : '发表身份加载失败',
            tone: selection.failure == null
                ? WenyouStatusTone.neutral
                : WenyouStatusTone.error,
            action: selection.failure == null
                ? null
                : TextButton(
                    onPressed: enabled ? selection.refresh : null,
                    child: const Text('重试'),
                  ),
          ),
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ThreadIdentityPicker(
            accountName: identity.accountName,
            accountAvatarUrl: identity.accountAvatarUrl,
            identities: [
              for (final role in selection.collection!.identities)
                role.display ??
                    RpIdentity(
                      id: role.identityId!,
                      nickname: role.nickname ?? '未设置',
                    ),
            ],
            unconfiguredIdentityIds: {
              for (final role in selection.collection!.identities)
                if (!role.hasRp) role.identityId!,
            },
            selectedIdentityId: selection.mode == PostIdentityMode.rp
                ? selection.identityId
                : null,
            canEdit: identity.canEdit,
            limit: selection.collection!.limit,
            enabled: enabled,
            justSwitched: _feedback != null,
            onSelected: _select,
            onEdit: widget.onSettings,
            onCreate: () => widget.onSettings(null),
          ),
          if (!locked && selection.failure != null) ...[
            SizedBox(height: tokens.space4),
            WenyouStatusBanner(
              key: const Key('post-composer-identity-notice'),
              message: '发表身份加载失败，已保留当前选择。',
              tone: WenyouStatusTone.error,
              action: TextButton(
                onPressed: enabled ? selection.refresh : null,
                child: const Text('重试'),
              ),
            ),
          ],
        ],
      );
    },
  );
}
