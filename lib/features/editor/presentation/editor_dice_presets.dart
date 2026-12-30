import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_dice_contract.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';

/// 仅保存规范表达式。调用时回填三个字段，不复用骰子节点或直接改正文。
Future<String?> showEditorDicePresets(
  BuildContext context,
  String accountId,
  String? notation,
) => showWenyouSheet<String>(
  context: context,
  builder: (_) => _DicePresets(accountId: accountId, notation: notation),
);

class _DicePresets extends ConsumerStatefulWidget {
  const _DicePresets({required this.accountId, required this.notation});
  final String accountId;
  final String? notation;

  @override
  ConsumerState<_DicePresets> createState() => _DicePresetsState();
}

class _DicePresetsState extends ConsumerState<_DicePresets> {
  String get _key => 'editor_dice_presets_v1:${widget.accountId}';
  List<String>? _items;
  bool _busy = false;
  VoidCallback? _retry;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    setState(() => _retry = null);
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getStringList(_key) ?? const <String>[];
      final valid = raw
          .map(MarkdownDiceContract.normalizeNotation)
          .whereType<String>()
          .toSet()
          .toList();
      if (mounted) setState(() => _items = valid);
    } on Object {
      if (mounted) setState(() => _retry = _read);
    }
  }

  Future<void> _write(List<String> next) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _retry = null;
    });
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted ||
          ref.read(sessionScopeProvider).accountId != widget.accountId) {
        return;
      }
      try {
        if (!await preferences.setStringList(_key, next)) {
          throw StateError('未保存常用骰子');
        }
      } on Object {
        // 偏好库先更新内存再落盘，写入失败时避免重开显示未保存的组合。
        await preferences.reload();
        rethrow;
      }
      if (mounted) setState(() => _items = next);
    } on Object {
      if (mounted) setState(() => _retry = () => _write(next));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(sessionScopeProvider).accountId;
    if (account != widget.accountId) return const SizedBox.shrink();
    final items = _items;
    final current = widget.notation;
    final failureMessage = items == null ? '加载失败' : '保存失败';
    return WenyouSheetBody(
      title: '常用骰子',
      slivers: [
        if (_retry case final retry?)
          SliverToBoxAdapter(
            child: WenyouFailureView(
              failure: UserFacingFailure(
                title: '常用骰子$failureMessage',
                message: failureMessage,
                recoveryAction: FailureRecoveryAction.retry,
                placement: FailurePresentationPlacement.inline,
                retainContent: true,
                actionLabel: '重试',
              ),
              onAction: retry,
            ),
          ),
        if (items == null && _retry == null)
          const SliverToBoxAdapter(
            child: Center(child: WenyouCircularProgressIndicator()),
          ),
        if (items != null) ...[
          if (current != null && !items.contains(current))
            SliverToBoxAdapter(
              child: OutlinedButton.icon(
                key: const Key('dice-save-preset'),
                onPressed: _busy ? null : () => _write([current, ...items]),
                icon: const WenyouIcon(WenyouIconIds.actionAdd),
                label: Text('保存 $current'),
              ),
            )
          else if (items.isEmpty)
            const SliverToBoxAdapter(child: Text('请先填写有效的骰子组合')),
          SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final value = items[index];
              return ListTile(
                key: ValueKey('dice-preset-$value'),
                contentPadding: EdgeInsets.zero,
                title: Text(value),
                enabled: !_busy,
                onTap: () => Navigator.of(context).pop(value),
                trailing: IconButton(
                  tooltip: '移除 $value',
                  icon: const WenyouIcon(WenyouIconIds.actionDelete),
                  onPressed: _busy
                      ? null
                      : () => _write([...items]..remove(value)),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
