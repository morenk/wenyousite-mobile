import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

class BackgroundLocalAlert {
  const BackgroundLocalAlert({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;
  final String title;
  final String body;
  final String payload;
}

abstract interface class BackgroundNotificationGateway {
  bool get isSupported;

  Stream<String> get notificationTaps;

  Future<void> initialize();

  Future<bool> canNotify();

  Future<bool> requestPermission();

  Future<void> showAlerts(List<BackgroundLocalAlert> alerts);

  Future<String?> takeLaunchPayload();
}

final backgroundNotificationGatewayProvider =
    Provider<BackgroundNotificationGateway>(
      (ref) => const _UnsupportedBackgroundNotificationGateway(),
    );

class _UnsupportedBackgroundNotificationGateway
    implements BackgroundNotificationGateway {
  const _UnsupportedBackgroundNotificationGateway();

  @override
  bool get isSupported => false;

  @override
  Stream<String> get notificationTaps => const Stream.empty();

  @override
  Future<bool> canNotify() async => false;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> showAlerts(List<BackgroundLocalAlert> alerts) async {}

  @override
  Future<String?> takeLaunchPayload() async => null;
}

class BackgroundOnlineState {
  const BackgroundOnlineState({
    required this.supported,
    this.isLoading = true,
    this.permissionDenied = false,
    this.failureMessage,
  });

  final bool supported;
  final bool isLoading;
  final bool permissionDenied;
  final String? failureMessage;

  bool get canRun =>
      supported && !isLoading && !permissionDenied && failureMessage == null;
}

class BackgroundOnlineController extends StateNotifier<BackgroundOnlineState> {
  BackgroundOnlineController(this._gateway)
    : super(BackgroundOnlineState(supported: _gateway.isSupported)) {
    _load();
  }

  final BackgroundNotificationGateway _gateway;
  int _operationEpoch = 0;
  Future<void>? _permissionRequest;

  /// 登录、切号和恢复只读取权限；系统授权框必须由明确点击触发。
  Future<void> activateForAuthenticatedSession() => refreshPermission();

  Future<void> requestPermissionFromUser() {
    return _permissionRequest ??= _requestPermission().whenComplete(() {
      _permissionRequest = null;
    });
  }

  Future<void> _requestPermission() async {
    if (!state.supported) return;
    final epoch = ++_operationEpoch;
    state = const BackgroundOnlineState(supported: true);
    try {
      await _gateway.initialize();
      final alreadyGranted = await _gateway.canNotify();
      final granted = alreadyGranted || await _gateway.requestPermission();
      if (!mounted || epoch != _operationEpoch) return;
      state = BackgroundOnlineState(
        supported: true,
        isLoading: false,
        permissionDenied: !granted,
      );
    } on Object {
      if (!mounted || epoch != _operationEpoch) return;
      state = const BackgroundOnlineState(
        supported: true,
        isLoading: false,
        permissionDenied: true,
        failureMessage: '后台在线提醒准备失败，请稍后重试。',
      );
    }
  }

  Future<void> refreshPermission() async {
    // 系统授权框返回时的 resumed 不得抢先覆盖仍在途的授权结果。
    if (_permissionRequest != null) return _permissionRequest;
    if (!state.supported) return;
    final epoch = ++_operationEpoch;
    try {
      final granted = await _gateway.canNotify();
      if (!mounted || epoch != _operationEpoch) return;
      state = BackgroundOnlineState(
        supported: true,
        isLoading: false,
        permissionDenied: !granted,
      );
    } on Object {
      if (!mounted || epoch != _operationEpoch) return;
      state = BackgroundOnlineState(
        supported: true,
        isLoading: false,
        permissionDenied: state.permissionDenied,
        failureMessage: '系统通知状态读取失败，请重试。',
      );
    }
  }

  Future<void> markPermissionDenied() async {
    if (!mounted || !state.supported) return;
    _operationEpoch++;
    state = BackgroundOnlineState(
      supported: state.supported,
      isLoading: false,
      permissionDenied: true,
    );
  }

  void markExecutionUnavailable({required bool blocked}) {
    if (!mounted || !state.supported) return;
    _operationEpoch++;
    state = BackgroundOnlineState(
      supported: true,
      isLoading: false,
      failureMessage: blocked
          ? '后台消息提醒不可用，请在系统设置中开启温油站通知及后台消息提醒。'
          : '后台消息提醒启动或运行失败，请回到温油站后重试。',
    );
  }

  Future<void> _load() async {
    if (!_gateway.isSupported) {
      state = const BackgroundOnlineState(supported: false, isLoading: false);
      return;
    }
    final epoch = _operationEpoch;
    try {
      await _gateway.initialize();
      final granted = await _gateway.canNotify();
      if (!mounted || epoch != _operationEpoch) return;
      state = BackgroundOnlineState(
        supported: true,
        isLoading: false,
        permissionDenied: !granted,
      );
    } on Object {
      if (!mounted || epoch != _operationEpoch) return;
      state = const BackgroundOnlineState(
        supported: true,
        isLoading: false,
        permissionDenied: true,
        failureMessage: '系统通知状态读取失败，请稍后重试。',
      );
    }
  }
}

final backgroundOnlineControllerProvider =
    StateNotifierProvider<BackgroundOnlineController, BackgroundOnlineState>((
      ref,
    ) {
      return BackgroundOnlineController(
        ref.watch(backgroundNotificationGatewayProvider),
      );
    });

enum BackgroundNotificationDestination {
  notification,
  directMessage,
  messageCenter,
}

class BackgroundNotificationPayload {
  const BackgroundNotificationPayload._(
    this.destination, {
    this.value,
    this.notificationId,
    this.recipientId,
  });

  factory BackgroundNotificationPayload.notification(
    String? location, {
    String? notificationId,
    String? recipientId,
  }) {
    final safeLocation = _safeNotificationLocation(location);
    return BackgroundNotificationPayload._(
      BackgroundNotificationDestination.notification,
      value: safeLocation,
      notificationId: recipientId == null ? null : notificationId,
      recipientId: notificationId == null ? null : recipientId,
    );
  }

  const BackgroundNotificationPayload.directMessage(String conversationId)
    : this._(
        BackgroundNotificationDestination.directMessage,
        value: conversationId,
      );

  const BackgroundNotificationPayload.messageCenter()
    : this._(BackgroundNotificationDestination.messageCenter);

  final BackgroundNotificationDestination destination;
  final String? value;
  final String? notificationId;
  final String? recipientId;

  String encode() => jsonEncode({
    'v': 1,
    'type': destination.name,
    if (value != null) 'value': value,
    if (notificationId != null) 'notificationId': notificationId,
    if (recipientId != null) 'recipientId': recipientId,
  });

  String get location => switch (destination) {
    BackgroundNotificationDestination.notification => value ?? '/notifications',
    BackgroundNotificationDestination.directMessage => Uri(
      pathSegments: ['', 'messages', value!],
    ).toString(),
    BackgroundNotificationDestination.messageCenter => '/notifications',
  };

  static BackgroundNotificationPayload? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> || decoded['v'] != 1) return null;
      final type = decoded['type'];
      final value = decoded['value'];
      final notificationId = decoded['notificationId'];
      final recipientId = decoded['recipientId'];
      if (notificationId != null || recipientId != null) {
        if (type != BackgroundNotificationDestination.notification.name ||
            !_validReceiptId(notificationId) ||
            !_validReceiptId(recipientId)) {
          return null;
        }
      }
      if (type == BackgroundNotificationDestination.notification.name) {
        if (value != null && value is! String) return null;
        return BackgroundNotificationPayload.notification(
          value as String?,
          notificationId: notificationId as String?,
          recipientId: recipientId as String?,
        );
      }
      if (type == BackgroundNotificationDestination.directMessage.name &&
          value is String &&
          value.trim().isNotEmpty) {
        return BackgroundNotificationPayload.directMessage(value.trim());
      }
      if (type == BackgroundNotificationDestination.messageCenter.name &&
          value == null) {
        return const BackgroundNotificationPayload.messageCenter();
      }
    } on Object {
      return null;
    }
    return null;
  }
}

bool _validReceiptId(Object? value) =>
    value is String &&
    value.length <= 200 &&
    RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(value);

String? _safeNotificationLocation(String? location) {
  final value = location?.trim();
  if (value == null || !value.startsWith('/')) return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.hasAuthority ||
      uri.hasFragment ||
      uri.toString() != value) {
    return null;
  }

  bool validQuery(Set<String> names) {
    if (!uri.hasQuery) return true;
    final query = uri.queryParametersAll;
    if (query.length != 1 || !names.contains(query.keys.single)) return false;
    final values = query.values.single;
    return values.length == 1 && _validReceiptId(values.single);
  }

  // 只接受通知实际使用的阅读坐标。主题管理页和详情页共用路由前缀。
  final allowed = switch (uri.pathSegments) {
    ['notifications'] => validQuery(const {'section'}),
    ['threads', final thread] =>
      _validReceiptId(thread) && validQuery(const {'post', 'subthread'}),
    ['threads', final thread, 'posts', final post, 'replies'] =>
      _validReceiptId(thread) &&
          _validReceiptId(post) &&
          validQuery(const {'post'}),
    ['moments', final moment] =>
      moment != 'bookmarks' &&
          _validReceiptId(moment) &&
          validQuery(const {'comment'}),
    ['users', final user] => _validReceiptId(user) && !uri.hasQuery,
    _ => false,
  };
  return allowed ? value : null;
}
