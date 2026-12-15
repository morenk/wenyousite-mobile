import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_write_guard.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/api_request_policy.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_catalog_ports.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_models.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_management_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/domain/subthread_management_models.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_management_models.dart';

export 'package:wenyousite_mobile/features/threads/application/thread_management_repository_ports.dart'
    show ThreadManagementRepository, threadManagementRepositoryProvider;

class ApiThreadManagementRepository implements ThreadManagementRepository {
  ApiThreadManagementRepository(
    this._threadsApi,
    this._categories, {
    this.roleMentionsSupported = false,
    this.textFontSupported = false,
    this.textFontV2Supported = false,
    this.textColorSupported = false,
  });

  final bool roleMentionsSupported;
  final bool textFontSupported;
  final bool textFontV2Supported;
  final bool textColorSupported;

  final ThreadsApi _threadsApi;
  final ThreadCategoryCatalogRepository _categories;

  @override
  Future<ThreadManagementBootstrap> load(String threadId) async {
    try {
      final responses = await Future.wait<Object>([
        _threadsApi.threadsFindById(id: threadId),
        _categories.fetchThreadCategories(refresh: true),
      ]);
      final threadEnvelope =
          (responses[0] as Response<ThreadsFindById200Response>).data;
      final catalog = responses[1] as List<ThreadCategory>;
      if (threadEnvelope == null) {
        throw const ApiFailure(userMessage: '主题管理信息加载失败，请稍后重试。');
      }
      final thread = _mapThread(threadEnvelope.data);
      if (!thread.canManage) {
        throw const ApiFailure(
          userMessage: '当前账号没有管理这个主题的权限。',
          httpStatus: 403,
          businessCode: 40300,
        );
      }
      final categories =
          catalog
              .map(
                (item) => ThreadManagementCategory(
                  slug: item.slug,
                  name: item.name,
                  description: item.description,
                  sortOrder: item.sortOrder,
                ),
              )
              .toList()
            ..sort((left, right) => left.sortOrder.compareTo(right.sortOrder));
      final currentCategory = thread.categorySlug;
      if (currentCategory != null &&
          !categories.any((item) => item.slug == currentCategory)) {
        categories.insert(
          0,
          ThreadManagementCategory(
            slug: currentCategory,
            name: '历史分类',
            sortOrder: -1,
            isSelectable: false,
          ),
        );
      }
      return ThreadManagementBootstrap(
        thread: thread,
        categories: List.unmodifiable(categories),
      );
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  @override
  Future<ThreadManagementSnapshot> update({
    required ThreadManagementSnapshot current,
    required ThreadManagementDraft draft,
  }) async {
    try {
      requireMentionWriteSupport(
        current.body,
        supported: roleMentionsSupported,
      );
      requireTextFontWriteSupport(
        current.body,
        supported: textFontSupported,
        v2Supported: textFontV2Supported,
      );
      requireTextColorWriteSupport(current.body, supported: textColorSupported);
      final normalizedTitle = draft.title.trim();
      if (current.defaultSubthreadId == null ||
          current.defaultSubthreadVersion <= 0) {
        throw const ApiFailure(userMessage: '主题正文暂时无法保存，请重新加载后重试。');
      }
      final response = await _threadsApi.threadsSaveAggregate(
        id: current.id,
        saveThreadAggregateDto: SaveThreadAggregateDto((builder) {
          builder
            ..markdownContractVersion = roleMentionsSupported
                ? SaveThreadAggregateDtoMarkdownContractVersionEnum.number6
                : null
            ..textFontVersion = textFontV2Supported
                ? SaveThreadAggregateDtoTextFontVersionEnum.number2
                : textFontSupported
                ? SaveThreadAggregateDtoTextFontVersionEnum.number1
                : null
            ..textColorVersion = textColorSupported
                ? SaveThreadAggregateDtoTextColorVersionEnum.number1
                : null
            ..version = current.version
            ..defaultSubthreadVersion = current.defaultSubthreadVersion
            ..content = MarkdownContent.normalize(current.body)
            ..tagNames.replace(draft.normalizedTagNames);
          if (current.bodyVersion != null) {
            builder.bodyVersion = current.bodyVersion;
          }
          if (normalizedTitle != current.title) builder.title = normalizedTitle;
          if (draft.categorySlug != current.categorySlug) {
            builder.category = draft.categorySlug;
          }
          if (draft.status != current.status) {
            builder.status = _mapSaveStatus(draft.status);
          }
          final postingPolicy = draft.defaultSubthreadPostingPolicy;
          if (postingPolicy != null &&
              postingPolicy != current.defaultSubthreadPostingPolicy) {
            builder.defaultSubthreadPostingPolicy = switch (postingPolicy) {
              SubthreadPostingPolicy.participants =>
                SaveThreadAggregateDtoDefaultSubthreadPostingPolicyEnum
                    .PARTICIPANTS,
              SubthreadPostingPolicy.collaborators =>
                SaveThreadAggregateDtoDefaultSubthreadPostingPolicyEnum
                    .COLLABORATORS,
              SubthreadPostingPolicy.players =>
                SaveThreadAggregateDtoDefaultSubthreadPostingPolicyEnum.PLAYERS,
            };
          }
          if (draft.visibility != current.visibility) {
            if (!current.isOwner) {
              throw const ApiFailure(
                userMessage: '只有主题楼主可以修改可见性。',
                httpStatus: 403,
                businessCode: 40301,
              );
            }
            builder.visibility =
                draft.visibility == ThreadManagementVisibility.private
                ? SaveThreadAggregateDtoVisibilityEnum.PRIVATE
                : SaveThreadAggregateDtoVisibilityEnum.PUBLIC;
          }
        }),
      );
      final envelope = response.data;
      if (envelope == null) {
        throw const ApiFailure(userMessage: '主题更新失败，请重试。');
      }
      return _mapThread(envelope.data);
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  @override
  Future<void> remove(String threadId) async {
    try {
      final response = await _threadsApi.threadsRemove(id: threadId);
      if (response.data == null) {
        throw const ApiFailure(userMessage: '删除失败，请重新加载。');
      }
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  // 通知和导出契约来自不同分支。只信任同步到本包的生成枚举，
  // 不按版本号推断能力，也不向旧服务发送试探性导出请求。
  static final _htmlFormat = ThreadExportDtoFormatEnum.values
      .where((value) => value.name == 'HTML')
      .firstOrNull;

  @override
  bool get supportsHtmlExport => _htmlFormat != null;

  @override
  Future<ThreadArchive> exportArchive(
    String threadId,
    ThreadArchiveOptions options,
  ) async {
    final format = switch (options.format) {
      ThreadArchiveFormat.html => _htmlFormat,
      ThreadArchiveFormat.text => ThreadExportDtoFormatEnum.TXT,
      ThreadArchiveFormat.markdown => ThreadExportDtoFormatEnum.MARKDOWN,
      ThreadArchiveFormat.both => ThreadExportDtoFormatEnum.BOTH,
    };
    if (format == null) {
      throw const ApiFailure(
        source: FailureSource.expected,
        reason: FailureReason.validation,
        recoveryAction: FailureRecoveryAction.none,
        diagnosticCode: unsupportedThreadArchiveFormatCode,
      );
    }
    try {
      final response = await _threadsApi.threadsExport(
        id: threadId,
        extra: ApiRequestPolicy.authenticatedNonReplayable.extra,
        threadExportDto: ThreadExportDto(
          (builder) => builder
            ..format = format
            ..includeAuthors = options.includeAuthors
            ..includeTimestamps = options.includeTimestamps
            ..includeFloorNumbers = options.includeFloorNumbers
            ..includeReplyTargets = options.includeReplyTargets
            ..includeSourceLinks = options.includeSourceLinks
            ..includeMedia = options.includeMedia,
        ),
      );
      final bytes = response.data;
      if (bytes == null ||
          bytes.length < 4 ||
          bytes[0] != 0x50 ||
          bytes[1] != 0x4b ||
          bytes[2] != 0x03 ||
          bytes[3] != 0x04) {
        throw ApiFailure.contractViolation(
          userMessage: '主题档案生成失败，请重新导出。',
          diagnosticCode: 'threads.export.invalid_zip',
        );
      }
      return (bytes: bytes, fileName: _exportFileName(response.headers));
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  String _exportFileName(Headers headers) {
    final disposition = headers.value('content-disposition');
    final encoded = disposition == null
        ? null
        : RegExp(
            r"filename\*=UTF-8''([^;]+)",
            caseSensitive: false,
          ).firstMatch(disposition)?.group(1);
    if (encoded != null) {
      try {
        final decoded = Uri.decodeComponent(encoded);
        if (decoded.length <= 120 &&
            decoded.toLowerCase().endsWith('.zip') &&
            !decoded.contains('/') &&
            !decoded.contains(r'\')) {
          return decoded;
        }
      } on FormatException {
        // 使用稳定回退名，不把响应头解析异常扩散到已经生成的档案。
      }
    }
    return 'wenyou-thread-export.zip';
  }

  ThreadManagementSnapshot _mapThread(ThreadDetailResponseDto dto) {
    final membershipRole = dto.currentMembership?.role;
    final canManage =
        dto.capabilities?.canManageThread ??
        (membershipRole == CurrentThreadMembershipResponseDtoRoleEnum.OWNER ||
            membershipRole ==
                CurrentThreadMembershipResponseDtoRoleEnum.COLLABORATOR);
    final isOwner =
        dto.capabilities?.isOwner ??
        (membershipRole == CurrentThreadMembershipResponseDtoRoleEnum.OWNER);
    final defaultSubthread = dto.defaultSubthreadId == null
        ? null
        : dto.subthreads
              .where((item) => item.id == dto.defaultSubthreadId)
              .firstOrNull;
    if (defaultSubthread == null) {
      throw const ApiFailure(userMessage: '主题正文加载失败，请稍后重新加载。');
    }
    final body = defaultSubthread.bodyPost;
    return ThreadManagementSnapshot(
      rpIdentityEnabled: dto.rpIdentityEnabled,
      id: dto.id,
      title: dto.title?.trim() ?? '',
      categorySlug: dto.category,
      status: switch (dto.status) {
        ThreadDetailResponseDtoStatusEnum.CLOSED =>
          ThreadManagementStatus.closed,
        ThreadDetailResponseDtoStatusEnum.FINISHED =>
          ThreadManagementStatus.finished,
        _ => ThreadManagementStatus.recruiting,
      },
      visibility:
          dto.visibility == ThreadDetailResponseDtoVisibilityEnum.PRIVATE
          ? ThreadManagementVisibility.private
          : ThreadManagementVisibility.public,
      version: dto.version.toInt(),
      published: dto.published,
      canManage: canManage,
      isOwner: isOwner,
      defaultSubthreadId: defaultSubthread.id,
      defaultSubthreadVersion: defaultSubthread.version.toInt(),
      defaultSubthreadPostingPolicy: switch (defaultSubthread.postingPolicy) {
        ThreadSubthreadResponseDtoPostingPolicyEnum.PARTICIPANTS =>
          SubthreadPostingPolicy.participants,
        ThreadSubthreadResponseDtoPostingPolicyEnum.COLLABORATORS =>
          SubthreadPostingPolicy.collaborators,
        ThreadSubthreadResponseDtoPostingPolicyEnum.PLAYERS =>
          SubthreadPostingPolicy.players,
        _ => throw ApiFailure.contractViolation(
          userMessage: '主贴发言权限加载失败，请稍后重试。',
          diagnosticCode: 'threads.manage.unknown_posting_policy',
        ),
      },
      bodyPostId: body?.id,
      bodyVersion: body?.version.toInt(),
      body: MarkdownContent.normalize(body?.content ?? ''),
      tagNames: List.unmodifiable(
        dto.topicTags.map((relation) => relation.tag.name.trim()),
      ),
    );
  }

  SaveThreadAggregateDtoStatusEnum _mapSaveStatus(
    ThreadManagementStatus status,
  ) {
    return switch (status) {
      ThreadManagementStatus.recruiting =>
        SaveThreadAggregateDtoStatusEnum.RECRUITING,
      ThreadManagementStatus.closed => SaveThreadAggregateDtoStatusEnum.CLOSED,
      ThreadManagementStatus.finished =>
        SaveThreadAggregateDtoStatusEnum.FINISHED,
    };
  }
}

final apiThreadManagementRepositoryProvider =
    Provider<ThreadManagementRepository>((ref) {
      final api = ref.watch(wenyouApiProvider);
      return ApiThreadManagementRepository(
        api.getThreadsApi(),
        ref.watch(threadCategoryCatalogRepositoryProvider),
        textFontSupported: ref.watch(appCapabilitiesProvider).textFontSupported,
        textFontV2Supported: ref
            .watch(appCapabilitiesProvider)
            .textFontV2Supported,
        textColorSupported: ref
            .watch(appCapabilitiesProvider)
            .textColorSupported,
        roleMentionsSupported: ref
            .watch(appCapabilitiesProvider)
            .roleMentionsSupported,
      );
    });
