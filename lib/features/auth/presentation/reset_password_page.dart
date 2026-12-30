import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/credential_input_policy.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_access_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_password_field.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/auth/application/password_recovery_controller.dart';
import 'package:wenyousite_mobile/features/auth/presentation/access_form.dart';

class PasswordResetRouteData {
  const PasswordResetRouteData({
    required this.initialEmail,
    this.resendSecondsRemaining,
    this.codeRecentlySent = false,
    this.codeDeliveryUncertain = false,
    this.deliveryNotice,
  });

  final String initialEmail;
  final int? resendSecondsRemaining;
  final bool codeRecentlySent;
  final bool codeDeliveryUncertain;
  final UserFacingFailure? deliveryNotice;
}

class PasswordResetLoginNotice {
  const PasswordResetLoginNotice();
}

class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({
    this.returnTo,
    this.initialEmail,
    this.resendSecondsRemaining,
    this.codeRecentlySent = false,
    this.codeDeliveryUncertain = false,
    this.deliveryNotice,
    super.key,
  });

  final String? returnTo;
  final String? initialEmail;
  final int? resendSecondsRemaining;
  final bool codeRecentlySent;
  final bool codeDeliveryUncertain;
  final UserFacingFailure? deliveryNotice;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailFieldKey = GlobalKey<FormFieldState<String>>();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  late final PasswordRecoverySeed _providerSeed;
  late bool _editingEmail;

  @override
  void initState() {
    super.initState();
    final initialEmail = widget.initialEmail?.trim().toLowerCase();
    _emailController.text = initialEmail ?? '';
    _editingEmail = initialEmail == null || initialEmail.isEmpty;
    _providerSeed = PasswordRecoverySeed(
      initialEmail: initialEmail,
      codeRecentlySent:
          widget.codeRecentlySent && (initialEmail?.isNotEmpty ?? false),
      codeDeliveryUncertain: widget.codeDeliveryUncertain,
      resendSecondsRemaining: widget.resendSecondsRemaining,
      codeDeliveryRequestId: widget.deliveryNotice?.problemNumber,
    );
  }

  final _guide = AccessFormGuide();

  @override
  void dispose() {
    _guide.dispose();
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (_editingEmail && !(_emailFieldKey.currentState?.validate() ?? false)) {
      _guide.revealField(_emailFieldKey);
      return;
    }
    FocusScope.of(context).unfocus();
    final codeMayHaveBeenSent = await ref
        .read(passwordRecoveryControllerProvider(_providerSeed).notifier)
        .requestCode(_emailController.text);
    if (!mounted) return;
    if (codeMayHaveBeenSent) {
      if (!ref
          .read(passwordRecoveryControllerProvider(_providerSeed))
          .codeDeliveryUncertain) {
        _codeController.clear();
      }
      setState(() => _editingEmail = false);
      _guide.revealField(const Key('reset-password-code'));
    } else {
      _guide.revealFailure();
    }
  }

  Future<void> _resetPassword() async {
    if (!_guide.validate(_formKey)) return;
    FocusScope.of(context).unfocus();
    final succeeded = await ref
        .read(passwordRecoveryControllerProvider(_providerSeed).notifier)
        .resetPassword(
          email: _emailController.text,
          code: _codeController.text,
          newPassword: _newPasswordController.text,
        );
    if (!mounted) return;
    if (!succeeded) {
      final failure = ref
          .read(passwordRecoveryControllerProvider(_providerSeed))
          .failure;
      _guide.revealFailure(
        isVerificationFailure(failure)
            ? const Key('reset-password-code')
            : null,
      );
      return;
    }
    TextInput.finishAutofillContext();
    context.goNamed(
      'login',
      queryParameters: {
        if (widget.returnTo != null) 'returnTo': widget.returnTo!,
      },
      extra: const PasswordResetLoginNotice(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final state = ref.watch(passwordRecoveryControllerProvider(_providerSeed));
    final requestedEmail = state.lastRequestedEmail;
    final currentEmail = _emailController.text.trim().toLowerCase();
    final showDeliveryState =
        requestedEmail != null &&
        requestedEmail.isNotEmpty &&
        (!_editingEmail || requestedEmail == currentEmail);
    final codeError = isVerificationFailure(state.failure);
    final error = state.failure != null && !state.codeDeliveryUncertain
        ? WenyouFailureBanner(
            key: _guide.failureKey,
            failure: state.failure!,
            action: TextButton(
              key: const Key('reset-password-error-dismiss'),
              onPressed: ref
                  .read(
                    passwordRecoveryControllerProvider(_providerSeed).notifier,
                  )
                  .clearFailure,
              child: const Text('知道了'),
            ),
          )
        : null;
    return WenyouAccessScaffold(
      step: 2,
      title: '重置密码',
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showDeliveryState && error == null) ...[
                WenyouStatusBanner(
                  key: const Key('reset-password-code-sent'),
                  tone: state.codeDeliveryUncertain
                      ? WenyouStatusTone.neutral
                      : WenyouStatusTone.success,
                  message: state.codeDeliveryUncertain ? '邮件可能已经发出' : '验证码已发送',
                  detail: state.codeDeliveryUncertain
                      ? [
                          '请检查收件箱和垃圾邮件。',
                          ?(state.failure == null
                              ? widget.deliveryNotice?.problemDetail
                              : wenyouFailureDetail(
                                  state.failure,
                                  treatAsWrite: true,
                                )),
                        ].join('\n')
                      : null,
                ),
                SizedBox(height: tokens.space12),
              ],
              if (_editingEmail)
                TextFormField(
                  key: _emailFieldKey,
                  focusNode: _guide.node(_emailFieldKey),
                  controller: _emailController,
                  enabled: !state.isBusy,
                  autofillHints: const [AutofillHints.email],
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: '注册邮箱',
                    prefixIcon: WenyouIcon(WenyouIconIds.statusMail),
                  ),
                  validator: (value) => CredentialInputPolicy.validateEmail(
                    value,
                    emptyMessage: '请输入注册邮箱',
                  ),
                  onChanged: (_) => setState(() {}),
                )
              else
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: tokens.space12,
                  children: [
                    Text(
                      _maskedEmail(_emailController.text),
                      key: const Key('reset-password-email-summary'),
                      style: Theme.of(context).textTheme.wenyouCompactTitle,
                    ),
                    OutlinedButton.icon(
                      key: const Key('reset-password-edit-email'),
                      onPressed: state.isBusy
                          ? null
                          : () => setState(() => _editingEmail = true),
                      icon: const WenyouIcon(WenyouIconIds.actionEdit),
                      label: const Text('修改邮箱'),
                    ),
                  ],
                ),
              SizedBox(height: tokens.space12),
              AccessVerificationRow(
                codeKey: const Key('reset-password-code'),
                sendKey: const Key('reset-password-request-code'),
                focusNode: _guide.node(const Key('reset-password-code')),
                controller: _codeController,
                busy: state.isBusy,
                sending: state.isRequestingCode,
                remaining: state.resendSecondsRemaining,
                onSend: _requestCode,
                sent: showDeliveryState,
              ),
              if (codeError && error != null) ...[
                SizedBox(height: tokens.space8),
                error,
              ],
              SizedBox(height: tokens.space16),
              WenyouPasswordField(
                textFieldKey: const Key('reset-password-new'),
                focusNode: _guide.node(const Key('reset-password-new')),
                controller: _newPasswordController,
                enabled: !state.isBusy,
                autofillHints: const [AutofillHints.newPassword],
                label: '新密码',
                helper: AccessPasswordHint(_newPasswordController),
                textInputAction: TextInputAction.next,
                validator: CredentialInputPolicy.validateNewPassword,
              ),
              SizedBox(height: tokens.space16),
              WenyouPasswordField(
                textFieldKey: const Key('reset-password-confirm'),
                focusNode: _guide.node(const Key('reset-password-confirm')),
                controller: _confirmPasswordController,
                enabled: !state.isBusy,
                autofillHints: const [AutofillHints.newPassword],
                label: '确认新密码',
                prefixIcon: WenyouIconIds.actionResetPassword,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: state.isBusy ? null : (_) => _resetPassword(),
                validator: (value) =>
                    value == _newPasswordController.text ? null : '两次输入的新密码不一致',
              ),
              if (!codeError && error != null) ...[
                SizedBox(height: tokens.space16),
                error,
              ],
              SizedBox(height: tokens.space16),
              Text(
                '重置成功后，账号会在所有设备上退出。',
                style: Theme.of(context).textTheme.wenyouCompactBody,
              ),
              SizedBox(height: tokens.space12),
              WenyouAsyncPrimaryButton(
                key: const Key('reset-password-submit'),
                label: '重置密码',
                loadingLabel: '正在重置密码',
                icon: WenyouIconIds.securityPassword,
                isLoading: state.isResetting,
                onPressed: state.isBusy ? null : _resetPassword,
              ),
              SizedBox(height: tokens.space12),
              WenyouAccessSwitch(
                back: true,
                key: const Key('reset-password-login'),
                onPressed: state.isBusy ? null : _goToLogin,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _goToLogin() {
    context.goNamed(
      'login',
      queryParameters: widget.returnTo == null
          ? const {}
          : {'returnTo': widget.returnTo!},
    );
  }
}

String _maskedEmail(String email) {
  final separator = email.indexOf('@');
  if (separator <= 0 || separator == email.length - 1) return email;
  final local = email.substring(0, separator);
  final visible = local.substring(0, 1);
  return '$visible***${email.substring(separator)}';
}
