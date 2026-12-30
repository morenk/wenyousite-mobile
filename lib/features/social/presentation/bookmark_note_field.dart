import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/social/application/bookmark_notes.dart';
import 'package:wenyousite_mobile/features/social/application/post_bookmark_repository_ports.dart';

class BookmarkNoteField extends StatelessWidget {
  const BookmarkNoteField({
    required this.controller,
    required this.enabled,
    super.key,
  });
  final TextEditingController controller;
  final bool enabled;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    key: const Key('post-bookmark-note-field'),
    maxLength: 200,
    maxLines: 3,
    minLines: 1,
    enableSuggestions: false,
    autocorrect: false,
    decoration: const InputDecoration(labelText: '私人备注（仅本机）', counterText: ''),
  );
}

class BookmarkNoteLink extends ConsumerWidget {
  const BookmarkNoteLink({required this.id, required this.enabled, super.key});
  final String id;
  final bool enabled;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewer = ref.watch(viewerScopeProvider);
    final user = viewer.session.accountId;
    if (user == null) return const SizedBox.shrink();
    final key = (accountId: user, postId: id);
    final provider = bookmarkNoteProvider(key);
    final note = ref.watch(provider);
    final saved = note.asData?.value;
    return TextButton.icon(
      key: ValueKey('post-note-$id'),
      onPressed: !enabled || note.isLoading
          ? null
          : () {
              if (note.hasError) {
                ref.invalidate(provider);
                return;
              }
              showDialog<void>(
                context: context,
                builder: (_) => _EditNote(
                  viewer: viewer,
                  noteKey: key,
                  initial: saved ?? '',
                ),
              );
            },
      style: TextButton.styleFrom(
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.symmetric(horizontal: context.wenyouTokens.space8),
        minimumSize: Size(
          context.wenyouTokens.minimumTouchTarget,
          context.wenyouTokens.space32,
        ),
        backgroundColor: context.wenyouTokens.softPanel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            context.wenyouTokens.radiusControl,
          ),
        ),
        foregroundColor: context.wenyouTokens.brandForeground,
        textStyle: Theme.of(context).textTheme.wenyouCaption,
      ),
      icon: WenyouIcon(
        note.hasError ? WenyouIconIds.statusOffline : WenyouIconIds.actionEdit,
        size: 16,
      ),
      label: Text(
        note.hasError ? '重试读取备注' : saved ?? '添加备注',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _EditNote extends ConsumerStatefulWidget {
  const _EditNote({
    required this.viewer,
    required this.noteKey,
    required this.initial,
  });
  final ViewerScope viewer;
  final NoteKey noteKey;
  final String initial;
  @override
  ConsumerState<_EditNote> createState() => _EditNoteState();
}

class _EditNoteState extends ConsumerState<_EditNote> {
  late final _text = TextEditingController(text: widget.initial);
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _commit() async {
    if (_saving || ref.read(viewerScopeProvider) != widget.viewer) return;
    setState(() => _saving = true);
    try {
      await ref.read(bookmarkNotesProvider).set(widget.noteKey, _text.text);
      if (!mounted || ref.read(viewerScopeProvider) != widget.viewer) return;
      ref.invalidate(bookmarkNoteProvider(widget.noteKey));
      Navigator.of(context).pop();
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '保存失败，请重试。';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(viewerScopeProvider) != widget.viewer ||
        !ref.watch(postBookmarksEnabledProvider)) {
      return WenyouNoticeDialog(
        title: '已退出收藏操作',
        content: const Text('请重新打开。'),
        onClose: () => Navigator.of(context).pop(),
      );
    }
    return WenyouNoticeDialog(
      title: '楼层备注',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BookmarkNoteField(controller: _text, enabled: !_saving),
          if (_error case final message?) Text(message),
        ],
      ),
      closeLabel: '取消',
      onClose: _saving ? null : () => Navigator.of(context).pop(),
      primaryAction: WenyouAsyncButton(
        label: '保存',
        isLoading: _saving,
        onPressed: _saving ? null : _commit,
      ),
    );
  }
}
