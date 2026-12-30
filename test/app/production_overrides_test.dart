import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wenyousite_mobile/app/production_overrides.dart';
import 'package:wenyousite_mobile/core/application/audio_download.dart';
import 'package:wenyousite_mobile/core/application/audio_playback.dart';
import 'package:wenyousite_mobile/core/application/profile_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_content_action_menu.dart';
import 'package:wenyousite_mobile/features/app_shell/application/mobile_update_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/application/startup_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/domain/contract_info.dart';
import 'package:wenyousite_mobile/features/auth/application/auth_ports.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_repository_ports.dart';
import 'package:wenyousite_mobile/features/drafts/application/content_draft_repository_ports.dart';
import 'package:wenyousite_mobile/features/editor/application/editor_snapshot_store_ports.dart';
import 'package:wenyousite_mobile/features/home/application/home_repository_ports.dart';
import 'package:wenyousite_mobile/features/media/application/audio_file_picker_ports.dart';
import 'package:wenyousite_mobile/features/media/application/audio_upload_ports.dart';
import 'package:wenyousite_mobile/features/media/application/media_upload_task_controller.dart';
import 'package:wenyousite_mobile/features/media/data/audio_upload_repository.dart'
    show ApiAudioUploadRepository;
import 'package:wenyousite_mobile/features/media/data/device_audio_download.dart';
import 'package:wenyousite_mobile/features/media/data/just_audio_playback_driver.dart';
import 'package:wenyousite_mobile/features/media/data/system_audio_file_picker.dart';
import 'package:wenyousite_mobile/features/moments/application/moment_repository_ports.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_repository_ports.dart';
import 'package:wenyousite_mobile/features/posts/application/post_repository_ports.dart';
import 'package:wenyousite_mobile/features/search/application/search_repository_ports.dart';
import 'package:wenyousite_mobile/features/social/application/post_bookmark_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_repository_ports.dart';
import 'package:wenyousite_mobile/features/users/application/me_profile_controller.dart';
import 'package:wenyousite_mobile/features/users/application/public_user_controller.dart';
import 'package:wenyousite_mobile/features/users/application/user_repository_ports.dart';
import 'package:wenyousite_mobile/features/wallet/application/wallet_repository_ports.dart';

void main() {
  test('阅读与消息按完整 5.47 版本启用，缺失、旧版和未知主版本保持原路径', () {
    expect(appCapabilitiesForContract(null).readingAndMessages, isFalse);
    for (final version in [
      '5.46.0-dev.20261217.1',
      '5.47',
      '6.0.0',
      '5.47.0-dev.20261229.1',
      '5.100.0',
    ]) {
      final capabilities = appCapabilitiesForContract(
        ContractInfo(contractVersion: version, markdownContractVersion: 5),
      );
      expect(
        capabilities.readingAndMessages,
        version == '5.47.0-dev.20261229.1' || version == '5.100.0',
        reason: version,
      );
    }
  });

  test('资料绑定只按服务能力开启，缺失保持旧表单', () {
    expect(
      appCapabilitiesForContract(null).rpIdentityProfileSupported,
      isFalse,
    );
    expect(
      appCapabilitiesForContract(
        const ContractInfo(
          contractVersion: '5.36.0-dev.20261005.1',
          markdownContractVersion: 5,
          rpIdentityProfileSupported: true,
        ),
      ).rpIdentityProfileSupported,
      isTrue,
    );
  });
  test('角色提及的支持与新写开关分开，旧meta保持关闭', () {
    expect(appCapabilitiesForContract(null).roleMentionsSupported, isFalse);
    for (final enabled in [false, true]) {
      final capabilities = appCapabilitiesForContract(
        ContractInfo(
          contractVersion: '5.35.0-dev.20261005.1',
          markdownContractVersion: 5,
          roleMentionsSupported: true,
          roleMentionsWriteEnabled: enabled,
        ),
      );
      expect(capabilities.roleMentionsSupported, isTrue);
      expect(capabilities.roleMentionsWriteEnabled, enabled);
    }
  });

  test('关系变更同时失效我的计数、本人公开资料和对方公开资料', () {
    final container = ProviderContainer(
      overrides: [
        ...productionProviderOverrides(),
        sessionScopeProvider.overrideWithValue(
          const SessionScope(accountId: 'me', generation: 1),
        ),
        meProfileControllerProvider.overrideWith(
          (ref) => MeProfileController(_MockMeRepository(), autoStart: false),
        ),
        publicUserControllerProvider.overrideWith(
          (ref, id) => PublicUserController(
            _MockPublicRepository(),
            id,
            autoStart: false,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final me = container.listen(meProfileControllerProvider, (_, _) {});
    final self = container.listen(
      publicUserControllerProvider('me'),
      (_, _) {},
    );
    final peer = container.listen(
      publicUserControllerProvider('peer'),
      (_, _) {},
    );
    addTearDown(me.close);
    addTearDown(self.close);
    addTearDown(peer.close);
    final beforeMe = container.read(meProfileControllerProvider.notifier);
    final beforeSelf = container.read(
      publicUserControllerProvider('me').notifier,
    );
    final beforePeer = container.read(
      publicUserControllerProvider('peer').notifier,
    );
    container.read(profileCacheInvalidatorProvider)('peer');
    expect(
      identical(container.read(meProfileControllerProvider.notifier), beforeMe),
      false,
    );
    expect(
      identical(
        container.read(publicUserControllerProvider('me').notifier),
        beforeSelf,
      ),
      false,
    );
    expect(
      identical(
        container.read(publicUserControllerProvider('peer').notifier),
        beforePeer,
      ),
      false,
    );
  });
  test('生产组合根绑定启动、公开浏览、创作与消息必需端口', () {
    final container = ProviderContainer(
      overrides: [
        ...productionProviderOverrides(),
        // 本用例验证端口绑定，不启动网络检查，避免销毁后的异步回调。
        startupControllerProvider.overrideWith(
          (ref) => StartupController(
            ref.watch(metaRepositoryProvider),
            ref.watch(appEnvironmentProvider),
            ref.read(sessionControllerProvider.notifier),
            mobileUpdateService: ref.watch(mobileUpdateServiceProvider),
            dismissStore: ref.watch(recommendedUpdateDismissStoreProvider),
            autoStart: false,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final mandatoryPorts = <ProviderListenable<Object?>>[
      metaRepositoryProvider,
      authRepositoryProvider,
      homeRepositoryProvider,
      threadDetailRepositoryProvider,
      searchRepositoryProvider,
      contentDraftRepositoryProvider,
      editorSnapshotStoreProvider,
      momentRepositoryProvider,
      postRepositoryProvider,
      postBookmarkRepositoryProvider,
      directMessageRepositoryProvider,
      notificationRepositoryProvider,
      walletRepositoryProvider,
      editorImagePickerPortProvider,
      mediaUploadGatewayPortProvider,
      audioPlaybackProvider,
      audioDownloadProvider,
      audioFilePickerProvider,
      audioUploadRepositoryProvider,
    ];

    for (final provider in mandatoryPorts) {
      expect(() => container.read(provider), returnsNormally);
    }
    expect(container.read(postBookmarkActionBuilderProvider), isNotNull);
    expect(
      container.read(audioPlaybackProvider),
      same(container.read(deviceAudioPlaybackProvider)),
    );
    expect(
      container.read(audioDownloadProvider),
      same(container.read(deviceAudioDownloadProvider)),
    );
    expect(
      container.read(audioFilePickerProvider),
      isA<SystemAudioFilePicker>(),
    );
    expect(
      container.read(audioUploadRepositoryProvider),
      isA<ApiAudioUploadRepository>(),
    );
  });

  test('Markdown v4 启用文字块对齐，v5 再启用图片块对齐', () {
    const v3 = ContractInfo(
      contractVersion: '5.14.0',
      markdownContractVersion: 3,
      stickersEnabled: true,
    );
    const v4 = ContractInfo(
      contractVersion: '5.14.0',
      markdownContractVersion: 4,
      directMessagesEnabled: true,
    );
    const v5 = ContractInfo(
      contractVersion: '5.15.0',
      markdownContractVersion: 5,
    );

    expect(appCapabilitiesForContract(v3).markdownAlignment, isFalse);
    expect(appCapabilitiesForContract(v3).markdownImageAlignment, isFalse);
    expect(appCapabilitiesForContract(v3).stickers, isTrue);
    expect(appCapabilitiesForContract(v4).markdownAlignment, isTrue);
    expect(appCapabilitiesForContract(v4).markdownImageAlignment, isFalse);
    expect(appCapabilitiesForContract(v4).directMessages, isTrue);
    expect(appCapabilitiesForContract(v5).markdownAlignment, isTrue);
    expect(appCapabilitiesForContract(v5).markdownImageAlignment, isTrue);
    expect(appCapabilitiesForContract(null).markdownAlignment, isFalse);
  });
}

class _MockMeRepository extends Mock implements MeProfileRepository {}

class _MockPublicRepository extends Mock implements PublicUserRepository {}
