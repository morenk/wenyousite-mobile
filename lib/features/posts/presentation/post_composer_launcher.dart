import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_composer_sheet.dart';
import 'package:wenyousite_mobile/features/posts/application/post_composer_draft.dart';
import 'package:wenyousite_mobile/features/posts/application/post_composer_drafts.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'post_composer_host.dart';
import 'post_composer_opening.dart';

Future<PostItem?> showPostComposerSheet({
  required BuildContext context,
  required PostComposerTarget target,
  PostComposerDraft? initialDraft,
  ValueChanged<PostComposerDraft?>? onDraftChanged,
  bool supportsRpIdentity = false,
}) {
  return showWenyouComposerSheet<PostItem>(
    context: context,
    isDismissible: false,
    // 正文及其嵌套字体列表保留顶部安全区，其他简短回复弹层维持原高度。
    useSafeArea: true,
    builder: (context) => Consumer(
      builder: (context, ref, _) {
        final scope = ref.read(sessionScopeProvider);
        final drafts = ref.read(postComposerDraftsProvider);
        final sharedKey = postComposerDraftKey(target);
        final shared = isSharedPostComposerTarget(target);
        // 无法识别账号时禁止落盘，待确认请求仍在当前会话按回复对象单独保留。
        final memoryKey = scope.accountId == null && shared
            ? postComposerLegacyDraftKey(target)
            : null;
        final key = memoryKey != null && drafts.containsKey(memoryKey)
            ? memoryKey
            : sharedKey;
        void saveDraft(PostComposerDraft? draft) {
          if (ref.read(sessionScopeProvider) != scope) return;
          if (shared && draft?.publishDraft?.pending != null) {
            // 已落盘的待确认请求由本机记录恢复，不能留在所有入口共用的缓存里。
            if (key == sharedKey) drafts.remove(sharedKey);
            if (memoryKey != null) {
              setPostComposerDraft(drafts, memoryKey, draft);
            }
          } else {
            setPostComposerDraft(drafts, key, draft);
          }
          onDraftChanged?.call(draft);
        }

        return PostComposerOpening(
          target: target,
          initialDraft: initialDraft ?? drafts[key],
          onDraftChanged: saveDraft,
          builder: (context, composer) => PostComposerRouteHost(
            localDraftTarget: composer.localDraftTarget,
            initialInsertion: shared ? target.initialContent : null,
            supportsRpIdentity: supportsRpIdentity,
            publishDraft: composer.publishDraft,
            target: composer.target,
            baseline: composer.baseline,
            onDraftChanged: composer.isolatedDraft ? null : saveDraft,
          ),
        );
      },
    ),
  );
}
