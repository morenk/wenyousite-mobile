import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/api_request_policy.dart';
import 'package:wenyousite_mobile/core/network/media_audio_mapper.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/optional_response_metadata.dart';
import 'package:wenyousite_mobile/features/app_shell/application/app_shell_ports.dart';
import 'package:wenyousite_mobile/features/app_shell/domain/contract_info.dart';
import 'package:wenyousite_mobile/features/app_shell/domain/mobile_update.dart';

export 'package:wenyousite_mobile/features/app_shell/application/app_shell_ports.dart'
    show MetaRepository;

class ApiMetaRepository implements MetaRepository {
  ApiMetaRepository(this._api);

  final WenyouApi _api;

  @override
  Future<ContractInfo> fetch() async {
    try {
      final response = await readWithOptionalMetadata(
        _api.getMetaApi().metaGetMeta(extra: ApiRequestPolicy.public.extra),
        _withoutNotice,
      );
      final data = response?.data;
      if (data == null) {
        throw const ApiFailure(userMessage: '暂时无法确认应用是否可用。');
      }
      final notice = data.maintenanceNotice;
      return ContractInfo(
        contractVersion: data.contractVersion,
        markdownContractVersion: data.markdownContractVersion.toInt(),
        buildSha: data.buildSha,
        maintenanceNotice: notice == null
            ? null
            : (
                title: notice.title.trim(),
                content: notice.content.trim(),
                startsAt: notice.startsAt.toUtc(),
                endsAt: notice.endsAt.toUtc(),
              ),
        audioUpload: mapAudioUploadPolicy(data.audioUpload),
        android: _policyFromDto(data.mobileCompatibility.android),
        ios: _policyFromDto(data.mobileCompatibility.ios),
        stickersEnabled: data.capabilities.stickers,
        directMessagesEnabled: data.capabilities.directMessages,
        pushNotificationsEnabled: data.capabilities.pushNotifications,
        roleMentionsSupported:
            data.capabilities.roleMentionsV6Supported ?? false,
        roleMentionsWriteEnabled:
            data.capabilities.roleMentionsV6WriteEnabled ?? false,
        textFontSupported:
            (data.capabilities.textFontV1Supported ?? false) ||
            (data.capabilities.textFontV2Supported ?? false),
        textFontV2Supported: data.capabilities.textFontV2Supported ?? false,
        textFontV2WriteEnabled:
            data.capabilities.textFontV2WriteEnabled ?? false,
        textFontWriteEnabled: data.capabilities.textFontV1WriteEnabled ?? false,
        textColorSupported: data.capabilities.textColorV1Supported ?? false,
        textColorWriteEnabled:
            data.capabilities.textColorV1WriteEnabled ?? false,
        rpIdentityProfileSupported:
            data.capabilities.rpIdentityProfileSupported ?? false,
      );
    } on DioException catch (error) {
      if (kDebugMode) {
        debugPrint(
          'meta response failed type=${error.type.name} '
          'status=${error.response?.statusCode} error=${error.error}',
        );
      }
      throw ApiFailure.fromDio(error);
    }
  }

  MetaGetMeta200Response? _withoutNotice(Map<String, Object?> envelope) {
    final data = envelope['data'];
    if (data is! Map<String, Object?> ||
        !data.containsKey('maintenanceNotice')) {
      return null;
    }
    return standardSerializers.deserializeWith(
      MetaGetMeta200Response.serializer,
      {
        ...envelope,
        'data': {...data}..remove('maintenanceNotice'),
      },
    );
  }

  MobilePlatformPolicy _policyFromDto(MobilePlatformCompatibilityDto dto) {
    return MobilePlatformPolicy(
      minimumSupportedBuild: _integerOrNull(dto.minimumSupportedBuild),
      recommendedBuild: _integerOrNull(dto.recommendedBuild),
      updateUrl: dto.updateUrl,
    );
  }

  int? _integerOrNull(num? value) {
    if (value == null || !value.isFinite || value < 1) return null;
    final integer = value.toInt();
    return integer == value ? integer : null;
  }
}

final apiMetaRepositoryProvider = Provider<MetaRepository>((ref) {
  return ApiMetaRepository(ref.watch(wenyouApiProvider));
});
