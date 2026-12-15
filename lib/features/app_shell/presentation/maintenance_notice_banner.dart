import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/app_shell/application/maintenance_notice_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/domain/contract_info.dart';

class MaintenanceNoticeBanner extends ConsumerWidget {
  const MaintenanceNoticeBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(maintenanceNoticeControllerProvider);
    if (notice == null) return const SizedBox.shrink();
    return _NoticeRow(
      key: ValueKey(notice),
      notice: notice,
      onDismiss: ref.read(maintenanceNoticeControllerProvider.notifier).dismiss,
    );
  }
}

class _NoticeRow extends StatefulWidget {
  const _NoticeRow({required this.notice, required this.onDismiss, super.key});

  final MaintenanceNotice notice;
  final VoidCallback onDismiss;

  @override
  State<_NoticeRow> createState() => _NoticeRowState();
}

class _NoticeRowState extends State<_NoticeRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final notice = widget.notice;
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    return WenyouContentFrame(
      top: tokens.space8,
      child: Material(
        color: tokens.panel,
        borderRadius: BorderRadius.circular(tokens.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSize(
          alignment: Alignment.topCenter,
          duration: wenyouMotionDuration(context, WenyouFoundationMotion.fast),
          curve: wenyouStandardMotionCurve,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: _titleButton(context)),
                  IconButton(
                    key: const Key('home-notice-dismiss'),
                    tooltip: '关闭公告',
                    onPressed: widget.onDismiss,
                    icon: WenyouIcon(
                      WenyouIconIds.actionClose,
                      color: tokens.mutedText,
                      size: 18,
                    ),
                  ),
                ],
              ),
              if (_expanded)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    tokens.space12,
                    0,
                    tokens.space12,
                    tokens.space12,
                  ),
                  child: Text(notice.content, style: text.wenyouCompactBody),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _titleButton(BuildContext context) {
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    final canExpand = widget.notice.title != widget.notice.content;
    return Semantics(
      button: canExpand,
      expanded: canExpand ? _expanded : null,
      child: InkWell(
        key: const Key('home-notice-toggle'),
        onTap: canExpand ? () => setState(() => _expanded = !_expanded) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: tokens.minimumTouchTarget),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.space12,
              tokens.space8,
              tokens.space4,
              tokens.space8,
            ),
            child: Row(
              children: [
                WenyouIcon(
                  WenyouIconIds.contentAnnouncement,
                  size: 18,
                  color: tokens.focus,
                ),
                SizedBox(width: tokens.space8),
                Expanded(
                  child: Text(
                    widget.notice.title,
                    style: text.wenyouCompactTitle,
                    maxLines: canExpand && !_expanded ? 2 : null,
                    overflow: canExpand && !_expanded
                        ? TextOverflow.ellipsis
                        : null,
                  ),
                ),
                if (canExpand)
                  WenyouIcon(
                    _expanded
                        ? WenyouIconIds.navigationCollapse
                        : WenyouIconIds.navigationExpand,
                    color: tokens.mutedText,
                    size: 16,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
