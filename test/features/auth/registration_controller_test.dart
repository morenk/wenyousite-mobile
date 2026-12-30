import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/core/network/session_remote.dart';
import 'package:wenyousite_mobile/core/storage/token_store.dart';
import 'package:wenyousite_mobile/features/auth/application/registration_controller.dart';
import 'package:wenyousite_mobile/features/auth/data/auth_repository.dart';

void main() {
  test('验证码的有效期独立于重发冷却，切换邮箱不延长投递', () {
    fakeAsync((time) {
      final repository = _FakeAuthRepository(
        onRequestCode: (_) async =>
            const RegistrationCodeInfo(expiresIn: Duration(seconds: 90)),
      );
      final controller = _controller(repository);
      unawaited(controller.requestCode('reader@example.com'));
      time.flushMicrotasks();
      time.elapse(const Duration(seconds: 60));
      expect(controller.state.resendSecondsRemaining, 0);
      expect(controller.state.codeExpiresInSeconds, 30);
      controller.editEmail();
      controller.emailChanged('other@example.com');
      time.elapse(const Duration(seconds: 7));
      controller.emailChanged('READER@EXAMPLE.COM');
      expect(controller.state.canResumeVerification, isTrue);
      controller.resumeVerification();
      expect(controller.state.codeExpiresInSeconds, 23);
      time.elapse(const Duration(seconds: 23));
      expect(controller.state.codeExpiresInSeconds, 0);
      expect(repository.requestCodeCalls, 1);
      controller.dispose();
      expect(time.periodicTimerCount, 0);
    });
  });

  test('不明投递不猜测有效期且保留更长的 Retry-After', () {
    fakeAsync((time) {
      final repository = _FakeAuthRepository(
        onRequestCode: (_) async => throw const ApiFailure(
          userMessage: '投递不明',
          businessCode: 42900,
          retryAfter: Duration(seconds: 90),
        ),
      );
      final controller = _controller(repository);
      unawaited(controller.requestCode('reader@example.com'));
      time.flushMicrotasks();
      time.elapse(const Duration(seconds: 61));
      expect(controller.state.resendSecondsRemaining, 29);
      expect(controller.state.codeExpiresInSeconds, isNull);
      controller.editEmail();
      unawaited(controller.requestCode('reader@example.com'));
      time.flushMicrotasks();
      expect(repository.requestCodeCalls, 1);
      controller.dispose();
    });
  });
  for (final uncertain in [false, true]) {
    test('修改邮箱保留原地址冷却，切换后再回来也不会重发，投递不明=$uncertain', () {
      fakeAsync((time) {
        final repository = _FakeAuthRepository(
          onRequestCode: (email) async {
            if (uncertain) {
              throw const ApiFailure(userMessage: '发码超时', businessCode: 42900);
            }
            return const RegistrationCodeInfo(expiresIn: Duration(minutes: 15));
          },
        );
        final controller = _controller(repository);
        unawaited(controller.requestCode('Case@Example.com'));
        time.flushMicrotasks();
        controller.editEmail();
        time.elapse(const Duration(seconds: 2));
        unawaited(controller.requestCode(' case@EXAMPLE.COM '));
        time.flushMicrotasks();
        expect(repository.requestCodeCalls, 1);
        expect(controller.state.resendSecondsRemaining, 58);
        unawaited(controller.requestCode('second@example.com'));
        time.flushMicrotasks();
        expect(repository.requestCodeCalls, 2);
        controller.editEmail();
        unawaited(controller.requestCode('case@example.com'));
        time.flushMicrotasks();
        expect(repository.requestCodeCalls, 2);
        time.elapse(const Duration(seconds: 58));
        expect(repository.requestCodeCalls, 2);
        unawaited(controller.requestCode('case@example.com'));
        time.flushMicrotasks();
        expect(repository.requestCodeCalls, 3);
        controller.dispose();
        expect(time.periodicTimerCount, 0);
      });
    });
  }

  test('冷却到零不自动重发，修改邮箱保留计时且dispose取消计时', () {
    fakeAsync((time) {
      final repository = _FakeAuthRepository();
      final controller = _controller(repository);
      unawaited(controller.requestCode('Case@Example.com'));
      time.flushMicrotasks();
      time.elapse(const Duration(seconds: 60));
      expect(controller.state.resendSecondsRemaining, 0);
      expect(repository.requestCodeCalls, 1);
      unawaited(controller.resendCode());
      time.flushMicrotasks();
      controller.editEmail();
      time.elapse(const Duration(seconds: 2));
      expect(controller.state.resendSecondsRemaining, 58);
      expect(controller.state.step, RegistrationStep.email);
      unawaited(controller.requestCode('new@example.com'));
      time.flushMicrotasks();
      controller.dispose();
      time.elapse(const Duration(minutes: 2));
      expect(repository.requestCodeCalls, 3);
      expect(time.periodicTimerCount, 0);
    });
  });

  test('确定失败使用Retry-After，保留原失败且不自动重发', () {
    fakeAsync((time) {
      const failure = ApiFailure(
        userMessage: '稍后重试',
        businessCode: 40001,
        retryAfter: Duration(seconds: 3),
        requestId: 'retry-after',
      );
      final repository = _FakeAuthRepository(
        onRequestCode: (_) => Future.error(failure),
      );
      final controller = _controller(repository);
      unawaited(controller.requestCode('Case@Example.com'));
      time.flushMicrotasks();
      expect(controller.state.failure, same(failure));
      expect(controller.state.resendSecondsRemaining, 3);
      controller.editEmail();
      unawaited(controller.requestCode('case@example.com'));
      time.flushMicrotasks();
      expect(repository.requestCodeCalls, 1);
      time.elapse(const Duration(seconds: 3));
      expect(controller.state.resendSecondsRemaining, 0);
      expect(repository.lastEmail, 'Case@Example.com');
      expect(repository.requestCodeCalls, 1);
      controller.dispose();
    });
  });

  test('dispose之后的发码成功不再创建冷却计时器', () async {
    final pending = Completer<RegistrationCodeInfo>();
    final controller = _controller(
      _FakeAuthRepository(onRequestCode: (_) => pending.future),
    );
    final request = controller.requestCode('new@example.com');
    controller.dispose();
    pending.complete(
      const RegistrationCodeInfo(expiresIn: Duration(minutes: 15)),
    );
    expect(await request, isFalse);
  });

  test('验证码请求规范化邮箱并进入带冷却的验证步骤', () async {
    final repository = _FakeAuthRepository();
    final controller = _controller(repository);
    addTearDown(controller.dispose);

    final succeeded = await controller.requestCode('  new@example.com  ');

    expect(succeeded, isTrue);
    expect(repository.lastEmail, 'new@example.com');
    expect(controller.state.step, RegistrationStep.verify);
    expect(controller.state.codeExpiresInSeconds, 900);
    expect(controller.state.resendSecondsRemaining, 60);
    expect(await controller.resendCode(), isFalse);
  });

  test('验证码请求期间拒绝重复提交', () async {
    final pending = Completer<RegistrationCodeInfo>();
    final repository = _FakeAuthRepository(
      onRequestCode: (_) => pending.future,
    );
    final controller = _controller(repository);
    addTearDown(controller.dispose);

    final first = controller.requestCode('new@example.com');
    final second = await controller.requestCode('new@example.com');
    pending.complete(
      const RegistrationCodeInfo(expiresIn: Duration(minutes: 15)),
    );

    expect(second, isFalse);
    expect(await first, isTrue);
    expect(repository.requestCodeCalls, 1);
  });

  test('429 视为投递结果不确定并固定冷却 60 秒', () async {
    final repository = _FakeAuthRepository(
      onRequestCode: (_) => throw const ApiFailure(
        userMessage: '操作太频繁，请稍后再试。',
        businessCode: 42900,
        requestId: 'rate-limit-request-id',
        retryAfter: Duration(seconds: 37),
      ),
    );
    final controller = _controller(repository);
    addTearDown(controller.dispose);

    expect(await controller.requestCode('new@example.com'), isTrue);

    expect(controller.state.status, RegistrationStatus.idle);
    expect(controller.state.step, RegistrationStep.verify);
    expect(controller.state.codeDeliveryUncertain, isTrue);
    expect(controller.state.failure?.requestId, 'rate-limit-request-id');
    expect(controller.state.resendSecondsRemaining, 60);
  });

  test('完成注册保存双 Token 并规范化验证码和用户名', () async {
    final repository = _FakeAuthRepository();
    final store = _MemoryTokenStore();
    final session = SessionController(store, _UnusedSessionRemote());
    final controller = RegistrationController(repository, session);
    addTearDown(controller.dispose);
    await controller.requestCode('new@example.com');

    final succeeded = await controller.complete(
      code: ' 123456 ',
      username: ' 新用户2 ',
      password: 'password123',
    );

    expect(succeeded, isTrue);
    expect(repository.lastCode, '123456');
    expect(repository.lastUsername, '新用户2');
    expect(store.value?.refreshToken, 'refresh-token');
    expect(session.state.isAuthenticated, isTrue);
  });

  test('验证码错误保留验证步骤和安全错误供修改重试', () async {
    final repository = _FakeAuthRepository(
      onComplete: (_, _, _, _) => throw const ApiFailure(
        userMessage: '验证码不正确，请检查后重试。',
        businessCode: 40112,
        requestId: 'verify-request-id',
      ),
    );
    final controller = _controller(repository);
    addTearDown(controller.dispose);
    await controller.requestCode('new@example.com');

    expect(
      await controller.complete(
        code: '000000',
        username: 'newuser',
        password: 'password123',
      ),
      isFalse,
    );

    expect(controller.state.step, RegistrationStep.verify);
    expect(controller.state.status, RegistrationStatus.failed);
    expect(controller.state.failure?.businessCode, 40112);
    expect(controller.state.failure?.requestId, 'verify-request-id');
  });
}

RegistrationController _controller(AuthRepository repository) {
  return RegistrationController(
    repository,
    SessionController(_MemoryTokenStore(), _UnusedSessionRemote()),
  );
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.onRequestCode, this.onComplete});

  final Future<RegistrationCodeInfo> Function(String email)? onRequestCode;
  final Future<SessionTokens> Function(
    String email,
    String code,
    String username,
    String password,
  )?
  onComplete;
  int requestCodeCalls = 0;
  String? lastEmail;
  String? lastCode;
  String? lastUsername;

  @override
  Future<RegistrationCodeInfo> requestRegistrationCode({
    required String email,
  }) {
    requestCodeCalls += 1;
    lastEmail = email;
    return onRequestCode?.call(email) ??
        Future.value(
          const RegistrationCodeInfo(expiresIn: Duration(minutes: 15)),
        );
  }

  @override
  Future<SessionTokens> completeRegistration({
    required String email,
    required String code,
    required String username,
    required String password,
  }) {
    lastEmail = email;
    lastCode = code;
    lastUsername = username;
    return onComplete?.call(email, code, username, password) ??
        Future.value(
          const SessionTokens(
            accessToken: 'access-token',
            refreshToken: 'refresh-token',
          ),
        );
  }

  @override
  Future<SessionTokens> login({
    required String account,
    required String password,
  }) => throw UnimplementedError();
}

class _MemoryTokenStore implements TokenStore {
  SessionTokens? value;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<SessionTokens?> read() async => value;

  @override
  Future<void> write(SessionTokens tokens) async => value = tokens;
}

class _UnusedSessionRemote implements SessionRemote {
  @override
  Future<void> logout(SessionTokens tokens) => throw UnimplementedError();

  @override
  Future<SessionTokens> refresh(String refreshToken) =>
      throw UnimplementedError();
}
