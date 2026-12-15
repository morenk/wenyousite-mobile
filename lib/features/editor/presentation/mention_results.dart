import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_avatar_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_selection_menu.dart';
import 'package:wenyousite_mobile/features/editor/domain/mention_models.dart';

/// 触摸和实体键盘操作同一份已渲染的候选，键盘高亮不取走正文焦点。
class MentionResults extends StatefulWidget {
  const MentionResults({
    required this.result,
    required this.showAllPlayers,
    required this.onAllPlayers,
    required this.onUser,
    super.key,
  });

  final MentionCandidatesResult result;
  List<MentionCandidate> get users => result.visibleUsers;
  final bool showAllPlayers;
  final VoidCallback onAllPlayers;
  final ValueChanged<MentionCandidate> onUser;

  @override
  State<MentionResults> createState() => MentionResultsState();
}

class MentionResultsState extends State<MentionResults> {
  final _scroll = ScrollController();
  final _highlight = GlobalKey();
  int? _highlighted;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int get _offset => widget.showAllPlayers ? 1 : 0;
  int get _count => widget.users.length + _offset;

  @override
  void didUpdateWidget(covariant MentionResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.users, widget.users) ||
        oldWidget.showAllPlayers != widget.showAllPlayers) {
      _highlighted = null;
    }
  }

  bool handleKey(KeyEvent event) {
    final key = event.logicalKey;
    if (_count == 0) return false;
    final current = _highlighted ?? 0;
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      final delta = key == LogicalKeyboardKey.arrowUp ? -1 : 1;
      final next = (current + delta) % _count;
      setState(() => _highlighted = next);
      // 跨首尾时目标行可能尚未在懒列表中构建。
      if (_scroll.hasClients && (next == 0 || next == _count - 1)) {
        _scroll.jumpTo(next == 0 ? 0 : _scroll.position.maxScrollExtent);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _highlight.currentContext;
        if (mounted && target != null && _highlighted == next) {
          Scrollable.ensureVisible(target, alignment: 0.5);
        }
      });
      return true;
    }
    if (event is KeyDownEvent &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.tab)) {
      if (current < _offset) {
        widget.onAllPlayers();
      } else {
        widget.onUser(widget.users[current - _offset]);
      }
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final users = widget.users;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 144),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final avatarSize = constraints.maxWidth < 264 ? 32.0 : 40.0;
          return ListView.builder(
            key: const Key('mention-results'),
            padding: EdgeInsets.zero,
            primary: false,
            controller: _scroll,
            shrinkWrap: true,
            itemCount: _count,
            itemBuilder: (context, index) => KeyedSubtree(
              key: index == _highlighted ? _highlight : null,
              child: _row(users, index, avatarSize),
            ),
          );
        },
      ),
    );
  }

  Widget _row(List<MentionCandidate> users, int index, double avatarSize) {
    if (index < _offset) {
      return WenyouSelectionTile(
        key: const Key('mention-all-players'),
        selected: index == _highlighted,
        leading: SizedBox.square(
          dimension: avatarSize,
          child: const Center(child: WenyouIcon(WenyouIconIds.identityMembers)),
        ),
        label: '全体玩家',
        supportingLabel: '仅楼主/协作者',
        onTap: widget.onAllPlayers,
      );
    }
    final candidate = users[index - _offset];
    final sameNames = users
        .where(
          (value) =>
              value.isRole &&
              value.id == candidate.id &&
              value.displayName == candidate.displayName,
        )
        .toList();
    final sameVisual =
        sameNames
            .where((value) => value.avatarUrl == candidate.avatarUrl)
            .length >
        1;
    final ordinal = sameNames.indexOf(candidate) + 1;
    return Semantics(
      label: candidate.isRole && sameNames.length > 1
          ? '同名角色 $ordinal，共 ${sameNames.length} 个'
          : null,
      child: WenyouSelectionTile(
        key: ValueKey('mention-user-${candidate.key}'),
        selected: index == _highlighted,
        maxLines: 1,
        leading: WenyouAvatar(
          username: candidate.displayName,
          avatarUrl: candidate.avatarUrl,
          size: avatarSize,
        ),
        label: candidate.displayName,
        supportingLabel: candidate.isRole
            ? '${candidate.supportingLabel}${sameVisual ? ' · $ordinal/${sameNames.length}' : ''}'
            : candidate.isExplicitAccount
            ? '站内身份'
            : candidate.relationLabel,
        onTap: () => widget.onUser(candidate),
      ),
    );
  }
}
