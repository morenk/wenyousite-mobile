import 'dart:convert';

import 'package:wenyousite_mobile/features/editor/editor_persistence.dart';
import 'package:wenyousite_mobile/features/media/application/pending_media_file_store_ports.dart';
import 'package:wenyousite_mobile/features/posts/application/post_composer_drafts.dart';
import 'package:wenyousite_mobile/features/posts/application/post_publish_draft.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';

// 普通草稿仍按主题共享。只有已提交且结果未知的请求需要保留确切回复对象。
String _pendingKey(
  String threadId,
  String subthreadId,
  String? parent,
  String? replyTo,
) => 'post:pending:${jsonEncode([threadId, subthreadId, parent, replyTo])}';

PendingPostCreate? _pending(Map<String, Object?>? draft) =>
    PostPublishDraft.fromJson(draft?['metadata'])?.pending;

bool _hasDraft(Map<String, Object?>? draft) {
  if (draft == null || draft['completed'] == true) return false;
  return _pending(draft) != null ||
      (draft['markdown'] as String? ?? '').trim().isNotEmpty ||
      (draft['images'] as List? ?? const []).isNotEmpty ||
      (draft['audios'] as List? ?? const []).isNotEmpty;
}

// 关闭加载中的弹层再快速打开另一处时，不能在复制与标记之间选中旧记录。
final _preparations = Expando<Future<void>>();

Future<({String target, bool isolated})> preparePostComposerLocalDraft({
  required PendingMediaFileStore store,
  required String accountId,
  required PostComposerTarget target,
}) {
  final previous = _preparations[store] ?? Future<void>.value();
  final result = previous.then((_) => _prepare(store, accountId, target));
  _preparations[store] = result.then<void>(
    (_) {},
    onError: (Object _, StackTrace _) {},
  );
  return result;
}

Future<({String target, bool isolated})> _prepare(
  PendingMediaFileStore store,
  String accountId,
  PostComposerTarget target,
) async {
  final sharedKey = 'post:${postComposerDraftKey(target)}';
  if (!isSharedPostComposerTarget(target)) {
    return (target: sharedKey, isolated: false);
  }
  final legacyKey = 'post:${postComposerLegacyDraftKey(target)}';
  final legacy = await store.read(accountId: accountId, target: legacyKey);
  final legacyPending = _pending(legacy);
  // 旧版未确认请求仍在原入口重试，不覆盖新建的主题共享草稿。
  if (legacyPending != null) {
    if (!pendingPostMatchesTarget(legacyPending, target)) {
      throw const FormatException('旧草稿回复对象不匹配');
    }
    return (target: legacyKey, isolated: true);
  }
  var shared = await store.read(accountId: accountId, target: sharedKey);
  final migratedFrom = shared?['migratedFrom'];
  if (migratedFrom is String &&
      (migratedFrom.startsWith('post:createFloor:${target.threadId}:') ||
          migratedFrom.startsWith('post:createReply:${target.threadId}:'))) {
    // 换到其他入口也先补齐迁移标记，避免下一次保存覆盖来源后旧稿复活。
    final source = migratedFrom == legacyKey
        ? legacy
        : await store.read(accountId: accountId, target: migratedFrom);
    if (source?['markdown'] is String) {
      await store.write(
        accountId: accountId,
        target: migratedFrom,
        payload: {'version': 1, 'completed': true, 'migratedTo': sharedKey},
      );
    }
  }
  final privateKey = _pendingKey(
    target.threadId,
    target.subthreadId,
    target.parentPostId,
    target.replyToPostId,
  );
  final saved = await store.read(accountId: accountId, target: privateKey);
  final savedPending = _pending(saved);
  if (savedPending != null && !pendingPostMatchesTarget(savedPending, target)) {
    throw const FormatException('待确认草稿回复对象不匹配');
  }
  final hasSaved = _hasDraft(saved);
  final pending = _pending(shared);
  final sameTarget =
      pending != null && pendingPostMatchesTarget(pending, target);
  // 切到空闲入口时让出共享位置。原入口已存在副本时，先补齐中断的迁移。
  final switching = !sameTarget && !hasSaved;
  final interrupted = sameTarget && hasSaved;
  if (pending != null && (switching || interrupted)) {
    final input = pending.input;
    final originalKey = _pendingKey(
      target.threadId,
      input.subthreadId,
      input.parentPostId,
      input.replyToPostId,
    );
    final original = sameTarget
        ? saved
        : await store.read(accountId: accountId, target: originalKey);
    if (original == null || !_hasDraft(original)) {
      await migrateEditorLocalDraft(
        store: store,
        accountId: accountId,
        source: sharedKey,
        target: originalKey,
        payload: shared!,
      );
    } else {
      // 上次可能在写完副本后中断。仅在确认是同一份请求时补标，避免误清或再次恢复。
      if (original['migratedFrom'] != sharedKey ||
          original['markdown'] != shared!['markdown'] ||
          jsonEncode(original['metadata']) != jsonEncode(shared['metadata'])) {
        throw const FormatException('待确认草稿已存在');
      }
      await store.write(
        accountId: accountId,
        target: sharedKey,
        payload: {'version': 1, 'completed': true, 'migratedTo': originalKey},
      );
    }
    shared = null;
  }
  if (hasSaved) {
    return (target: privateKey, isolated: true);
  }
  if ((shared == null || shared['completed'] == true) &&
      migratedFrom != legacyKey &&
      legacy?['markdown'] is String) {
    await migrateEditorLocalDraft(
      store: store,
      accountId: accountId,
      source: legacyKey,
      target: sharedKey,
      payload: legacy!,
    );
  }
  return (target: sharedKey, isolated: false);
}
