import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyou_api/wenyou_api.dart'
    show ThreadExportDto, ThreadExportDtoFormatEnum;
import 'package:wenyousite_mobile/core/config/app_environment.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/api_request_policy.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_management_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_management_repository.dart';

import '../../support/scripted_http_client_adapter.dart';

void main() {
  final contract =
      jsonDecode(
            File('contracts/thread-export-v1-fixtures.json').readAsStringSync(),
          )
          as Map<String, Object?>;
  late ProviderContainer container;
  late ThreadManagementRepository repository;
  setUp(() {
    container = ProviderContainer(
      overrides: [
        appEnvironmentProvider.overrideWithValue(
          const AppEnvironment(apiBaseUrl: 'https://export.invalid/api/v1'),
        ),
      ],
    );
    repository = container.read(apiThreadManagementRepositoryProvider);
  });
  tearDown(() => container.dispose());

  test('导出面板能力来自实际打包的契约，不从版本号或预览样例推断', () {
    final api =
        jsonDecode(File('contracts/openapi.json').readAsStringSync()) as Map;
    final schema = api['components']['schemas']['ThreadExportDto'] as Map;
    final format = schema['properties']['format'] as Map;
    final formats = format['enum'] as List;
    final expected = (contract['formats'] as List).cast<Map>().map(
      (item) => item['format'],
    );
    expect(api['info']['version'], contract['apiContractVersion']);
    expect(formats, unorderedEquals(expected));
    expect(
      ThreadExportDtoFormatEnum.values.map((value) => value.name),
      unorderedEquals([
        ...expected,
        ThreadExportDtoFormatEnum.unknownDefaultOpenApi.name,
      ]),
    );
    expect(format['default'], contract['serverDefault']);
    expect(ThreadExportDto().format?.name, 'BOTH');
    expect(repository.supportsHtmlExport, isTrue);
    expect(repository.supportsHtmlExport, formats.contains('HTML'));
  });

  test('生成客户端透传格式、富文本能力头、不可重放标记及原始 ZIP 字节', () async {
    const bytes = 'PK\x03\x04test';
    final adapter = ScriptedHttpClientAdapter(
      (_) async => const ScriptedHttpResponse(
        statusCode: 200,
        data: bytes,
        headers: {
          'content-type': ['application/zip'],
          'content-disposition': [
            "attachment; filename*=UTF-8''%E6%98%9F%E6%B5%B7.zip",
          ],
        },
      ),
    );
    container.read(dioProvider).httpClientAdapter = adapter;
    const formats = {
      'HTML': ThreadArchiveFormat.html,
      'TXT': ThreadArchiveFormat.text,
      'MARKDOWN': ThreadArchiveFormat.markdown,
      'BOTH': ThreadArchiveFormat.both,
    };
    for (final item in (contract['formats'] as List).cast<Map>()) {
      final wire = item['format'] as String;
      if (wire == 'HTML' && !repository.supportsHtmlExport) {
        await expectLater(
          repository.exportArchive(
            'thread-1',
            const ThreadArchiveOptions(format: ThreadArchiveFormat.html),
          ),
          throwsA(
            isA<ApiFailure>()
                .having(
                  (error) => error.reason,
                  'reason',
                  FailureReason.validation,
                )
                .having(
                  (error) => error.recoveryAction,
                  'recovery',
                  FailureRecoveryAction.none,
                )
                .having(
                  (error) => error.diagnosticCode,
                  'code',
                  unsupportedThreadArchiveFormatCode,
                ),
          ),
        );
        expect(adapter.requests, isEmpty);
        continue;
      }
      final archive = await repository.exportArchive(
        'thread-1',
        ThreadArchiveOptions(format: formats[wire]!),
      );
      final request = adapter.requests.last;
      expect(request.data['format'], wire);
      expect(request.path, '/api/v1/threads/thread-1/export');
      expect(request.extra[ApiRequestExtraKeys.noAutomaticReplay], isTrue);
      expect(request.headers['X-Markdown-Contract-Version'], '6');
      expect(request.headers['X-Text-Font-Version'], '2');
      expect(request.headers['X-Text-Color-Version'], '1');
      expect(archive.bytes, bytes.codeUnits);
      expect(archive.fileName, '星海.zip');
    }
  });

  test('二进制下载的错误信封保留业务码，畸形正文按普通失败处理', () async {
    for (final item in (contract['retryCases'] as List).cast<Map>()) {
      final code = item['code'] as int;
      final status = item['status'] as int;
      final adapter = ScriptedHttpClientAdapter(
        (_) async => ScriptedHttpResponse.json({
          'code': code,
          'message': '测试',
        }, statusCode: status),
      );
      container.read(dioProvider).httpClientAdapter = adapter;
      await expectLater(
        repository.exportArchive(
          'thread-1',
          const ThreadArchiveOptions(format: ThreadArchiveFormat.text),
        ),
        throwsA(
          isA<ApiFailure>()
              .having((e) => e.httpStatus, 'httpStatus', status)
              .having((e) => e.businessCode, 'code', code),
        ),
      );
      expect(adapter.requests, hasLength(1));
    }
    for (final body in ['41301 Bad Gateway', '{"code":41301.5}']) {
      container.read(dioProvider).httpClientAdapter = ScriptedHttpClientAdapter(
        (_) async => ScriptedHttpResponse(statusCode: 413, data: body),
      );
      await expectLater(
        repository.exportArchive(
          'thread-1',
          const ThreadArchiveOptions(format: ThreadArchiveFormat.markdown),
        ),
        throwsA(
          isA<ApiFailure>().having((e) => e.businessCode, 'code', isNull),
        ),
      );
    }
  });
}
