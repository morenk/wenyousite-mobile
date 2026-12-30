import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/bookmark_folder_catalog.dart';
import 'package:wenyousite_mobile/core/application/bookmark_folder_catalog_controller.dart';
import 'package:wenyousite_mobile/core/models/bookmark_folder_models.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_bookmark_folder_create_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_bookmark_folder_management.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_browse_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';

typedef BookmarkFolderContentBuilder =
    Widget Function(
      BuildContext context,
      BookmarkFolderContentKind kind,
      BookmarkFolderItem folder,
      Future<void> Function() refreshCatalog,
    );

class BookmarkFolderCatalogPage extends ConsumerStatefulWidget {
  const BookmarkFolderCatalogPage({
    required this.contentBuilder,
    this.postContentBuilder,
    this.initialKind,
    super.key,
  });

  final BookmarkFolderContentKind? initialKind;
  final BookmarkFolderContentBuilder contentBuilder;
  final Widget? Function(WidgetRef ref)? postContentBuilder;

  @override
  ConsumerState<BookmarkFolderCatalogPage> createState() =>
      _BookmarkFolderCatalogPageState();
}

class _BookmarkFolderCatalogPageState
    extends ConsumerState<BookmarkFolderCatalogPage> {
  late BookmarkFolderContentKind _kind =
      widget.initialKind ?? BookmarkFolderContentKind.thread;
  final _selectedFolderIds = <BookmarkFolderContentKind, String>{};
  bool _posts = false;

  @override
  Widget build(BuildContext context) {
    final postContent = widget.postContentBuilder?.call(ref);
    final posts = _posts && postContent != null;
    final provider = bookmarkFolderCatalogControllerProvider(_kind);
    final state = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final selectedFolder = _selectedFolder(state);
    return WenyouBrowseScaffold(
      label: '我的收藏',
      header: Row(
        children: [
          Expanded(
            child: WenyouContentTabs<String>(
              key: const Key('bookmark-kind-tabs'),
              keyPrefix: 'bookmark-kind',
              semanticsLabel: '收藏类型',
              placement: WenyouTabPlacement.toolbar,
              options: [
                const WenyouFilterOption(
                  value: 'thread',
                  label: '主题',
                  keyValue: 'thread',
                ),
                const WenyouFilterOption(
                  value: 'moment',
                  label: '动态',
                  keyValue: 'moment',
                ),
                if (postContent != null)
                  const WenyouFilterOption(
                    value: 'post',
                    label: '楼层',
                    keyValue: 'post',
                  ),
              ],
              selected: posts ? 'post' : _kind.name,
              enabled: !state.isBusy,
              onSelected: (kind) => setState(() {
                _posts = kind == 'post';
                if (!_posts) {
                  _kind = BookmarkFolderContentKind.values.byName(kind);
                }
              }),
            ),
          ),
          if (!posts && selectedFolder != null && !selectedFolder.isDefault)
            WenyouAsyncIconButton(
              key: Key('bookmark-folder-manage-${_kind.name}'),
              label: '管理收藏夹',
              loadingLabel: '正在管理收藏夹',
              icon: WenyouIconIds.actionMore,
              isLoading: state.isManaging,
              onPressed: state.isBusy
                  ? null
                  : () => _manageFolder(selectedFolder, notifier),
            ),
          if (!posts)
            WenyouAsyncIconButton(
              key: Key('bookmark-folder-create-${_kind.name}'),
              label: '新建收藏夹',
              icon: WenyouIconIds.actionAddFolder,
              isLoading: state.isCreating,
              onPressed:
                  state.phase == BookmarkFolderCatalogPhase.ready &&
                      !state.isBusy
                  ? () => _createFolder(provider, notifier)
                  : null,
            ),
        ],
      ),
      body: posts
          ? postContent
          : Column(
              children: [
                if (state.phase == BookmarkFolderCatalogPhase.ready &&
                    selectedFolder != null)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: wenyouHorizontalPagePadding(context),
                    ),
                    child: WenyouConstrainedWidth(
                      child: Row(
                        key: const Key('bookmark-folder-filter-row'),
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: WenyouDropdownFilter<String>(
                                key: const Key('bookmark-folder-menu'),
                                optionKeyPrefix: 'bookmark-folder',
                                tooltip: '切换收藏夹',
                                appearance:
                                    WenyouDropdownFilterAppearance.quiet,
                                enabled: !state.isBusy,
                                selected: selectedFolder.id,
                                options: [
                                  for (final folder in state.folders)
                                    WenyouFilterOption(
                                      value: folder.id,
                                      keyValue: folder.id,
                                      label: folder.name,
                                      supportingLabel:
                                          '${folder.bookmarkCount} 条收藏',
                                    ),
                                ],
                                onSelected: (folderId) => setState(
                                  () => _selectedFolderIds[_kind] = folderId,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: context.wenyouTokens.space8),
                          Text(
                            '${selectedFolder.bookmarkCount} 条收藏',
                            key: const Key('bookmark-folder-count'),
                            style: Theme.of(context).textTheme.wenyouCaption
                                .copyWith(
                                  color: context.wenyouTokens.mutedText,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (state.phase == BookmarkFolderCatalogPhase.ready &&
                    state.failure != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      wenyouHorizontalPagePadding(context),
                      context.wenyouTokens.space8,
                      wenyouHorizontalPagePadding(context),
                      0,
                    ),
                    child: WenyouRetryFailure(
                      key: const Key('bookmark-folder-refresh-failure'),
                      inline: true,
                      failure: state.failure,
                      onRetry: state.isBusy ? null : notifier.refresh,
                      retryLabel: '重新刷新',
                    ),
                  ),
                Expanded(child: _body(state, notifier, selectedFolder)),
              ],
            ),
    );
  }

  BookmarkFolderItem? _selectedFolder(BookmarkFolderCatalogState state) {
    if (state.phase != BookmarkFolderCatalogPhase.ready ||
        state.folders.isEmpty) {
      return null;
    }
    final requestedId = _selectedFolderIds[_kind];
    for (final folder in state.folders) {
      if (folder.id == requestedId) return folder;
    }
    if (requestedId != null) return null;
    return state.folders.where((folder) => folder.isDefault).firstOrNull ??
        state.folders.first;
  }

  Widget _body(
    BookmarkFolderCatalogState state,
    BookmarkFolderCatalogController notifier,
    BookmarkFolderItem? selectedFolder,
  ) {
    return switch (state.phase) {
      BookmarkFolderCatalogPhase.loading => const WenyouPageBody(
        maxWidth: 600,
        child: WenyouListSkeleton(label: '正在加载收藏'),
      ),
      BookmarkFolderCatalogPhase.failed => WenyouPageBody(
        maxWidth: 600,
        child: WenyouRetryFailure(
          panel: true,
          icon: WenyouIconIds.statusOffline,
          title: '收藏加载失败',
          message: state.failure?.userMessage ?? '请稍后重试。',
          failure: state.failure,
          retryKey: Key('bookmark-folder-catalog-retry-${_kind.name}'),
          onRetry: notifier.load,
          retryLabel: '重试',
        ),
      ),
      BookmarkFolderCatalogPhase.ready =>
        selectedFolder == null
            ? WenyouPageBody(
                maxWidth: 600,
                child: WenyouPanel(
                  child: WenyouEmptyState(
                    icon: WenyouIconIds.contentFolder,
                    title: '还没有收藏夹',
                    action: FilledButton.icon(
                      onPressed: state.isBusy
                          ? null
                          : () => _createFolder(
                              bookmarkFolderCatalogControllerProvider(_kind),
                              notifier,
                            ),
                      icon: const WenyouIcon(WenyouIconIds.actionAddFolder),
                      label: const Text('新建收藏夹'),
                    ),
                  ),
                ),
              )
            : widget.contentBuilder(
                context,
                _kind,
                selectedFolder,
                notifier.refresh,
              ),
    };
  }

  Future<void> _createFolder(
    AutoDisposeStateNotifierProvider<
      BookmarkFolderCatalogController,
      BookmarkFolderCatalogState
    >
    provider,
    BookmarkFolderCatalogController notifier,
  ) async {
    notifier.clearActionFailure();
    final folder = await showWenyouBookmarkFolderCreateDialog(
      context: context,
      onCreate: notifier.createFolder,
      readFailure: () => ref.read(provider).actionFailure,
    );
    if (!mounted || folder == null) return;
    setState(() => _selectedFolderIds[_kind] = folder.id);
    showWenyouSnackBar(
      context,
      '已新建“${folder.name}”。',
      tone: WenyouSnackBarTone.success,
    );
  }

  Future<void> _manageFolder(
    BookmarkFolderItem folder,
    BookmarkFolderCatalogController notifier,
  ) async {
    if (folder.isDefault || notifier.isBusy) return;
    final action = await showWenyouBookmarkFolderManageSheet(
      context: context,
      folder: folder,
    );
    if (!mounted || action == null) return;
    notifier.clearActionFailure();
    switch (action) {
      case BookmarkFolderManagementAction.rename:
        await showWenyouBookmarkFolderRenameDialog(
          context: context,
          folder: folder,
          onRename: (name) => notifier.renameFolder(folder.id, name),
          readFailure: () => notifier.actionFailure,
        );
        return;
      case BookmarkFolderManagementAction.delete:
        final result = await showWenyouBookmarkFolderDeleteDialog(
          context: context,
          onDelete: () async {
            final deleted = await notifier.deleteFolder(folder.id);
            if (deleted != null && mounted) {
              setState(
                () => _selectedFolderIds[_kind] = deleted.destinationFolderId,
              );
            }
            return deleted;
          },
          readFailure: () => notifier.actionFailure,
        );
        if (!mounted || result == null) return;
        await notifier.refresh();
        if (!mounted) return;
        showWenyouSnackBar(
          context,
          '收藏已移到默认收藏夹。',
          tone: WenyouSnackBarTone.success,
        );
        return;
    }
  }
}
