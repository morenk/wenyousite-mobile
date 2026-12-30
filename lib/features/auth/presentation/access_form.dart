import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/credential_input_policy.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_verification_code_field.dart';

/// 以表单字段的真实顺序定位错误，先等禁用状态和行内错误完成重排。
class AccessFormGuide {
  final _nodes = <Key, FocusNode>{};
  final failureKey = GlobalKey();

  FocusNode node(Key key) => _nodes.putIfAbsent(key, () => FocusNode());

  bool validate(GlobalKey<FormState> form) {
    final errors = form.currentState?.validateGranularly();
    if (errors == null) return false;
    if (errors.isEmpty) return true;
    // 验证码输入行按约束自适应，在布局时才挂载，Form 的注册顺序不等于屏幕顺序。
    double topOf(FormFieldState<Object?> field) {
      final box = field.context.findRenderObject();
      return box is RenderBox && box.hasSize
          ? box.localToGlobal(Offset.zero).dy
          : double.infinity;
    }

    final field = errors.reduce((a, b) => topOf(a) <= topOf(b) ? a : b);
    _reveal(
      _nodes[field.widget.key],
      () => field.mounted ? field.context : null,
    );
    return false;
  }

  void revealField(Key key) {
    final focus = _nodes[key];
    _reveal(focus, () => focus?.context);
  }

  void revealFailure([Key? field]) {
    _reveal(_nodes[field], () => failureKey.currentContext);
  }

  void _reveal(FocusNode? node, BuildContext? Function() location) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = location();
      if (context == null || !context.mounted) return;
      if (node?.context != null) node?.requestFocus();
      Scrollable.ensureVisible(context, alignment: 0.4);
    });
  }

  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    _nodes.clear();
  }
}

bool isVerificationFailure(ApiFailure? failure) =>
    const {40111, 40112, 40113, 40114}.contains(failure?.businessCode);

/// 按可用空间决定是否同行，避免大字、长重试时间把输入区挤成一列。
class AccessVerificationRow extends StatelessWidget {
  const AccessVerificationRow({
    required this.codeKey,
    required this.sendKey,
    required this.focusNode,
    required this.controller,
    required this.busy,
    required this.sending,
    required this.remaining,
    required this.onSend,
    this.sent = true,
    super.key,
  });

  final Key codeKey;
  final Key sendKey;
  final FocusNode focusNode;
  final TextEditingController controller;
  final bool busy;
  final bool sending;
  final bool sent;
  final int remaining;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final label = remaining > 0
        ? '$remaining 秒后可重发'
        : sent
        ? '重新发送验证码'
        : '发送验证码';
    final field = WenyouVerificationCodeField(
      textFieldKey: codeKey,
      focusNode: focusNode,
      controller: controller,
      enabled: !busy,
      textInputAction: TextInputAction.next,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final sameRow =
            constraints.maxWidth >= 280 &&
            scaler.scale(16) <= 17 &&
            remaining <= 999;
        final send = WenyouAsyncButton(
          key: sendKey,
          label: label,
          compact: sameRow,
          expand: !sameRow,
          variant: WenyouAsyncButtonVariant.outlined,
          loadingLabel: '正在发送验证码',
          isLoading: sending,
          icon: sameRow ? null : WenyouIconIds.actionSend,
          onPressed: busy || remaining > 0 ? null : onSend,
        );
        if (!sameRow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              field,
              SizedBox(height: tokens.space8),
              send,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: field),
            SizedBox(width: tokens.space8),
            Padding(
              padding: EdgeInsets.only(top: tokens.space4),
              child: send,
            ),
          ],
        );
      },
    );
  }
}

class AccessPasswordHint extends StatelessWidget {
  const AccessPasswordHint(this.controller, {super.key});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) {
        final password = value.text;
        final missing = CredentialInputPolicy.missingPasswordRequirements(
          password,
        );
        final valid = missing.isEmpty;
        return Row(
          children: [
            if (valid) ...[
              WenyouIcon(
                WenyouIconIds.actionConfirm,
                size: 16,
                color: tokens.success,
              ),
              SizedBox(width: tokens.space4),
            ],
            Flexible(
              child: Text(
                valid
                    ? '密码符合要求'
                    : password.isEmpty
                    ? '8–100 位，包含字母和数字'
                    : '还需${missing.join('、')}',
                style: Theme.of(context).textTheme.wenyouCaption.copyWith(
                  color: valid ? tokens.success : tokens.mutedText,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
