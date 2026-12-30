import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/resend_cooldown.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/auth/application/auth_ports.dart';

enum PasswordRecoveryAction { requestingCode, resetting }

class PasswordRecoverySeed {
  const PasswordRecoverySeed({
    this.initialEmail,
    this.codeRecentlySent = false,
    this.resendSecondsRemaining,
    this.codeDeliveryUncertain = false,
    this.codeDeliveryRequestId,
  });

  final String? initialEmail;
  final bool codeRecentlySent;
  final int? resendSecondsRemaining;
  final bool codeDeliveryUncertain;
  final String? codeDeliveryRequestId;
}

class PasswordRecoveryState {
  const PasswordRecoveryState({
    this.action,
    this.lastRequestedEmail,
    this.resendSecondsRemaining = 0,
    this.failure,
    this.codeDeliveryUncertain = false,
    this.codeDeliveryRequestId,
  });

  final PasswordRecoveryAction? action;
  final String? lastRequestedEmail;
  final int resendSecondsRemaining;
  final ApiFailure? failure;
  final bool codeDeliveryUncertain;
  final String? codeDeliveryRequestId;

  bool get isBusy => action != null;
  bool get isRequestingCode => action == PasswordRecoveryAction.requestingCode;
  bool get isResetting => action == PasswordRecoveryAction.resetting;

  PasswordRecoveryState copyWith({
    PasswordRecoveryAction? action,
    String? lastRequestedEmail,
    int? resendSecondsRemaining,
    ApiFailure? failure,
    bool clearAction = false,
    bool clearFailure = false,
    bool clearRequestedEmail = false,
    bool? codeDeliveryUncertain,
    String? codeDeliveryRequestId,
  }) {
    return PasswordRecoveryState(
      action: clearAction ? null : action ?? this.action,
      lastRequestedEmail: clearRequestedEmail
          ? null
          : lastRequestedEmail ?? this.lastRequestedEmail,
      resendSecondsRemaining:
          resendSecondsRemaining ?? this.resendSecondsRemaining,
      failure: clearFailure ? null : failure ?? this.failure,
      codeDeliveryUncertain:
          codeDeliveryUncertain ?? this.codeDeliveryUncertain,
      codeDeliveryRequestId: codeDeliveryUncertain == false
          ? null
          : codeDeliveryRequestId ?? this.codeDeliveryRequestId,
    );
  }
}

class PasswordRecoveryController extends StateNotifier<PasswordRecoveryState> {
  PasswordRecoveryController(this._repository, PasswordRecoverySeed seed)
    : super(
        PasswordRecoveryState(
          lastRequestedEmail: seed.codeRecentlySent
              ? _normalizeEmail(seed.initialEmail ?? '')
              : null,
          resendSecondsRemaining: seed.codeRecentlySent
              ? seed.resendSecondsRemaining ?? resendCooldown.inSeconds
              : 0,
          codeDeliveryUncertain: seed.codeDeliveryUncertain,
          codeDeliveryRequestId: seed.codeDeliveryRequestId,
        ),
      ) {
    if (seed.codeRecentlySent) {
      _startCooldown(state.resendSecondsRemaining);
    }
  }

  static const resendCooldown = Duration(seconds: 60);

  final PasswordRecoveryRepository _repository;
  late final _cooldown = ResendCooldown(
    isActive: () => mounted,
    onTick: (remaining) =>
        state = state.copyWith(resendSecondsRemaining: remaining),
  );

  Future<bool> requestCode(String email) async {
    if (state.isBusy || state.resendSecondsRemaining > 0) return false;
    final normalizedEmail = _normalizeEmail(email);
    state = state.copyWith(
      action: PasswordRecoveryAction.requestingCode,
      clearFailure: true,
    );
    try {
      await _repository.requestCode(email: normalizedEmail);
      if (!mounted) return false;
      state = state.copyWith(
        clearAction: true,
        clearFailure: true,
        lastRequestedEmail: normalizedEmail,
        resendSecondsRemaining: resendCooldown.inSeconds,
        codeDeliveryUncertain: false,
      );
      _startCooldown(resendCooldown.inSeconds);
      return true;
    } on Object catch (error) {
      if (!mounted) return false;
      final failure = _asFailure(error, '重置验证码发送失败，请稍后重试。');
      if (failure.hasUnknownWriteOutcome) {
        state = state.copyWith(
          clearAction: true,
          lastRequestedEmail: normalizedEmail,
          resendSecondsRemaining: max(
            resendCooldown.inSeconds,
            failure.retryAfter?.inSeconds ?? 0,
          ),
          codeDeliveryUncertain: true,
          codeDeliveryRequestId:
              failure.shouldExposeRequestId(treatAsWrite: true)
              ? failure.requestId
              : null,
          failure: failure,
        );
        _startCooldown(state.resendSecondsRemaining);
        return true;
      }
      final retrySeconds = failure.retryAfter?.inSeconds ?? 0;
      state = state.copyWith(
        clearAction: true,
        failure: failure,
        resendSecondsRemaining: retrySeconds,
        codeDeliveryUncertain: false,
      );
      if (retrySeconds > 0) _startCooldown(retrySeconds);
      return false;
    }
  }

  Future<bool> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    if (state.isBusy) return false;
    state = state.copyWith(
      action: PasswordRecoveryAction.resetting,
      clearFailure: true,
      // 投递不明时不能把旧提示变成“已发送”，也不能覆盖本次重置错误。
      clearRequestedEmail: state.codeDeliveryUncertain,
      codeDeliveryUncertain: false,
    );
    try {
      await _repository.resetPassword(
        email: _normalizeEmail(email),
        code: code.trim(),
        newPassword: newPassword,
      );
      if (!mounted) return false;
      _cooldown.cancel();
      state = state.copyWith(clearAction: true, clearFailure: true);
      return true;
    } on Object catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        clearAction: true,
        failure: _asFailure(error, '密码重置失败，请稍后重试。'),
      );
      return false;
    }
  }

  void clearFailure() {
    if (state.failure == null) return;
    state = state.copyWith(clearFailure: true);
  }

  void _startCooldown(int seconds) => _cooldown.start(seconds);

  @override
  void dispose() {
    _cooldown.cancel();
    super.dispose();
  }
}

String _normalizeEmail(String email) => email.trim().toLowerCase();

ApiFailure _asFailure(Object error, String fallback) {
  return mapApplicationFailure(error, fallback);
}

final passwordRecoveryControllerProvider = StateNotifierProvider.autoDispose
    .family<
      PasswordRecoveryController,
      PasswordRecoveryState,
      PasswordRecoverySeed
    >((ref, seed) {
      return PasswordRecoveryController(
        ref.watch(passwordRecoveryRepositoryProvider),
        seed,
      );
    }, dependencies: [passwordRecoveryRepositoryProvider]);
