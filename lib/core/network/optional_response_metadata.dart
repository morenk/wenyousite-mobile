import 'package:dio/dio.dart';

/// 仅在生成客户端解码成功响应失败时，允许调用方去掉不兼容的可选字段。
/// 复用同一份响应和生成类型，绝不重发请求或掩盖其他契约错误。
Future<T?> readWithOptionalMetadata<T extends Object>(
  Future<Response<T>> request,
  T? Function(Map<String, Object?> envelope) recover,
) async {
  try {
    return (await request).data;
  } on DioException catch (error, stack) {
    final response = error.response;
    final raw = response?.data;
    if (error.type != DioExceptionType.unknown ||
        error.requestOptions.method != 'GET' ||
        response?.statusCode != 200 ||
        raw is! Map<String, Object?> ||
        raw['code'] != 0) {
      rethrow;
    }
    try {
      final result = recover(raw);
      if (result != null) return result;
    } on Object {
      Error.throwWithStackTrace(error, stack);
    }
    rethrow;
  }
}
