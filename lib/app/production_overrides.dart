import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/app/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/application/atomic_editor_clipboard.dart';
import 'package:wenyousite_mobile/core/application/audio_download.dart';
import 'package:wenyousite_mobile/core/application/audio_playback.dart';
import 'package:wenyousite_mobile/core/application/background_execution.dart';
import 'package:wenyousite_mobile/core/application/background_online_reminders.dart';
import 'package:wenyousite_mobile/core/application/bookmark_folder_catalog.dart';
import 'package:wenyousite_mobile/core/application/document_saver.dart';
import 'package:wenyousite_mobile/core/application/image_gallery.dart';
import 'package:wenyousite_mobile/core/application/notification_guidance.dart';
import 'package:wenyousite_mobile/core/application/profile_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/navigation/navigation_link_writer.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/platform/android_background_execution_gateway.dart';
import 'package:wenyousite_mobile/core/platform/android_background_notification_gateway.dart';
import 'package:wenyousite_mobile/core/platform/device_document_saver.dart';
import 'package:wenyousite_mobile/core/platform/device_image_gallery.dart';
import 'package:wenyousite_mobile/core/storage/shared_preferences_notification_guidance_store.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_content_action_menu.dart';
import 'package:wenyousite_mobile/features/app_shell/application/clipboard_navigation_coordinator.dart';
import 'package:wenyousite_mobile/features/app_shell/application/clipboard_navigation_ports.dart';
import 'package:wenyousite_mobile/features/app_shell/application/mobile_release_ports.dart';
import 'package:wenyousite_mobile/features/app_shell/application/mobile_update_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/application/mobile_update_notice_ports.dart';
import 'package:wenyousite_mobile/features/app_shell/application/startup_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/data/device_clipboard_navigation_gateway.dart';
import 'package:wenyousite_mobile/features/app_shell/data/handled_clipboard_navigation_store.dart';
import 'package:wenyousite_mobile/features/app_shell/data/meta_repository.dart';
import 'package:wenyousite_mobile/features/app_shell/data/mobile_release_repository.dart';
import 'package:wenyousite_mobile/features/app_shell/data/mobile_update_notice_store.dart';
import 'package:wenyousite_mobile/features/app_shell/data/mobile_update_service.dart';
import 'package:wenyousite_mobile/features/app_shell/data/recommended_update_dismiss_store.dart';
import 'package:wenyousite_mobile/features/app_shell/domain/contract_info.dart';
import 'package:wenyousite_mobile/features/auth/application/auth_ports.dart';
import 'package:wenyousite_mobile/features/auth/data/auth_repository.dart';
import 'package:wenyousite_mobile/features/auth/data/password_recovery_repository.dart';
import 'package:wenyousite_mobile/features/direct_messages/data/direct_message_repository.dart';
import 'package:wenyousite_mobile/features/drafts/data/content_draft_repository.dart';
import 'package:wenyousite_mobile/features/editor/application/editor_text_color_preferences_ports.dart';
import 'package:wenyousite_mobile/features/editor/data/editor_snapshot_store.dart';
import 'package:wenyousite_mobile/features/editor/data/editor_text_color_preferences_store.dart';
import 'package:wenyousite_mobile/features/editor/data/mention_candidate_repository.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_atomic_clipboard.dart';
import 'package:wenyousite_mobile/features/home/data/home_repository.dart';
import 'package:wenyousite_mobile/features/media/application/audio_file_picker_ports.dart';
import 'package:wenyousite_mobile/features/media/application/audio_upload_ports.dart';
import 'package:wenyousite_mobile/features/media/application/avatar_image_ports.dart';
import 'package:wenyousite_mobile/features/media/application/image_crop_ports.dart';
import 'package:wenyousite_mobile/features/media/application/media_upload_task_controller.dart';
import 'package:wenyousite_mobile/features/media/application/pending_media_file_store_ports.dart';
import 'package:wenyousite_mobile/features/media/application/photo_library_ports.dart';
import 'package:wenyousite_mobile/features/media/application/profile_cover_image_ports.dart';
import 'package:wenyousite_mobile/features/media/application/reading_gallery_controller.dart';
import 'package:wenyousite_mobile/features/media/data/audio_upload_repository.dart'
    show apiAudioUploadRepositoryProvider;
import 'package:wenyousite_mobile/features/media/data/device_audio_download.dart';
import 'package:wenyousite_mobile/features/media/data/device_photo_library.dart';
import 'package:wenyousite_mobile/features/media/data/image_crop_processor.dart';
import 'package:wenyousite_mobile/features/media/data/just_audio_playback_driver.dart';
import 'package:wenyousite_mobile/features/media/data/media_upload_repository.dart';
import 'package:wenyousite_mobile/features/media/data/private_pending_media_file_store.dart';
import 'package:wenyousite_mobile/features/media/data/reading_gallery_repository.dart';
import 'package:wenyousite_mobile/features/media/data/system_audio_file_picker.dart';
import 'package:wenyousite_mobile/features/media/data/unified_image_picker.dart';
import 'package:wenyousite_mobile/features/moderation/data/moderation_appeal_repository.dart';
import 'package:wenyousite_mobile/features/moments/application/moment_draft_store_ports.dart';
import 'package:wenyousite_mobile/features/moments/data/moment_bookmark_repository.dart';
import 'package:wenyousite_mobile/features/moments/data/moment_draft_store.dart';
import 'package:wenyousite_mobile/features/moments/data/moment_repository.dart';
import 'package:wenyousite_mobile/features/notifications/data/notification_repository.dart';
import 'package:wenyousite_mobile/features/posts/application/post_identity_preference_ports.dart';
import 'package:wenyousite_mobile/features/posts/application/post_thread_context_ports.dart';
import 'package:wenyousite_mobile/features/posts/data/post_discussion_author_repository.dart';
import 'package:wenyousite_mobile/features/posts/data/post_repository.dart';
import 'package:wenyousite_mobile/features/posts/data/shared_preferences_post_identity_store.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_identity_profile_preview.dart';
import 'package:wenyousite_mobile/features/reports/data/report_repository.dart';
import 'package:wenyousite_mobile/features/search/application/search_history.dart';
import 'package:wenyousite_mobile/features/search/data/search_history_store.dart';
import 'package:wenyousite_mobile/features/search/data/search_repository.dart';
import 'package:wenyousite_mobile/features/settings/application/settings_repository_ports.dart';
import 'package:wenyousite_mobile/features/settings/data/account_deletion_repository.dart';
import 'package:wenyousite_mobile/features/settings/data/credential_security_repository.dart';
import 'package:wenyousite_mobile/features/settings/data/login_session_repository.dart';
import 'package:wenyousite_mobile/features/social/application/bookmark_notes.dart';
import 'package:wenyousite_mobile/features/social/application/user_relation_list_controller.dart';
import 'package:wenyousite_mobile/features/social/data/bookmark_list_repository.dart';
import 'package:wenyousite_mobile/features/social/data/post_bookmark_repository.dart';
import 'package:wenyousite_mobile/features/social/data/secure_bookmark_notes.dart';
import 'package:wenyousite_mobile/features/social/data/thread_interaction_repository.dart';
import 'package:wenyousite_mobile/features/social/data/thread_subscription_repository.dart';
import 'package:wenyousite_mobile/features/social/data/user_relation_list_repository.dart';
import 'package:wenyousite_mobile/features/social/data/user_relation_repository.dart';
import 'package:wenyousite_mobile/features/social/post_bookmarks.dart';
import 'package:wenyousite_mobile/features/stickers/data/sticker_repository.dart';
import 'package:wenyousite_mobile/features/tags/data/tag_repository.dart';
import 'package:wenyousite_mobile/features/thread_feed/application/cover_animation_source_ports.dart';
import 'package:wenyousite_mobile/features/thread_feed/data/device_cover_animation_source.dart';
import 'package:wenyousite_mobile/features/thread_feed/data/thread_category_catalog_repository.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_catalog.dart';
import 'package:wenyousite_mobile/features/thread_identity/data/thread_identity_repository.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_ports.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_profile.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_reading_history_ports.dart';
import 'package:wenyousite_mobile/features/threads/data/shared_preferences_thread_reading_history.dart';
import 'package:wenyousite_mobile/features/threads/data/subthread_management_repository.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_compose_repository.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_detail_repository.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_invitation_repository.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_management_repository.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_member_management_repository.dart';
import 'package:wenyousite_mobile/features/users/application/me_profile_controller.dart';
import 'package:wenyousite_mobile/features/users/application/public_user_controller.dart';
import 'package:wenyousite_mobile/features/users/application/user_repository_ports.dart';
import 'package:wenyousite_mobile/features/users/data/avatar_repository.dart';
import 'package:wenyousite_mobile/features/users/data/me_profile_repository.dart';
import 'package:wenyousite_mobile/features/users/data/profile_cover_repository.dart';
import 'package:wenyousite_mobile/features/users/data/public_user_repository.dart';
import 'package:wenyousite_mobile/features/wallet/data/wallet_repository.dart';

List<Override> productionProviderOverrides() => [
  photoLibraryProvider.overrideWith((ref) => DevicePhotoLibrary()),
  atomicEditorClipboardReaderProvider.overrideWith(
    (ref) => ref.watch(editorAtomicClipboardReaderProvider),
  ),
  editorTextColorPreferenceStoreProvider.overrideWithValue(
    const SharedPreferencesEditorTextColorStore(),
  ),
  navigationLinkWriterProvider.overrideWith(
    (ref) => ref.watch(clipboardNavigationCoordinatorProvider).copyLink,
  ),
  postIdentityPreferenceStoreProvider.overrideWith(
    (ref) => SharedPreferencesPostIdentityStore(),
  ),
  threadReadingHistoryProvider.overrideWith(
    (ref) => SharedPreferencesThreadReadingHistory(),
  ),
  mobileUpdateNoticeStoreProvider.overrideWithValue(
    const SharedPreferencesMobileUpdateNoticeStore(),
  ),
  mobileReleaseRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiMobileReleaseRepositoryProvider),
  ),
  readingGalleryRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiReadingGalleryRepositoryProvider),
  ),
  pendingMediaFileStoreProvider.overrideWithValue(
    PrivatePendingMediaFileStore(),
  ),
  notificationGuidanceStoreProvider.overrideWithValue(
    const SharedPreferencesNotificationGuidanceStore(),
  ),
  backgroundExecutionGatewayProvider.overrideWith(
    (ref) => ref.watch(androidBackgroundExecutionGatewayProvider),
  ),
  coverAnimationSourceProvider.overrideWith(
    (ref) => ref.watch(deviceCoverAnimationSourceProvider),
  ),
  clipboardNavigationGatewayProvider.overrideWith(
    (ref) => ref.watch(deviceClipboardNavigationGatewayProvider),
  ),
  handledClipboardNavigationStoreProvider.overrideWith(
    (ref) =>
        ref.watch(sharedPreferencesHandledClipboardNavigationStoreProvider),
  ),
  backgroundNotificationGatewayProvider.overrideWith(
    (ref) => ref.watch(androidBackgroundNotificationGatewayProvider),
  ),
  imageGalleryServiceProvider.overrideWith(
    (ref) => ref.watch(deviceImageGalleryServiceProvider),
  ),
  documentSaverProvider.overrideWith(
    (ref) => ref.watch(deviceDocumentSaverProvider),
  ),
  metaRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiMetaRepositoryProvider),
  ),
  mobileUpdateServiceProvider.overrideWith(
    (ref) => ref.watch(deviceMobileUpdateServiceProvider),
  ),
  recommendedUpdateDismissStoreProvider.overrideWith(
    (ref) => ref.watch(sharedPreferencesRecommendedUpdateDismissStoreProvider),
  ),
  authRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiAuthRepositoryProvider),
  ),
  passwordRecoveryRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiPasswordRecoveryRepositoryProvider),
  ),
  contentDraftRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiContentDraftRepositoryProvider),
  ),
  directMessageRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiDirectMessageRepositoryProvider),
  ),
  editorSnapshotStoreProvider.overrideWith(
    (ref) => ref.watch(databaseEditorSnapshotStoreProvider),
  ),
  mentionCandidateRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiMentionCandidateRepositoryProvider),
  ),
  threadComposeRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadComposeRepositoryProvider),
  ),
  avatarRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiAvatarRepositoryProvider),
  ),
  profileCoverRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiProfileCoverRepositoryProvider),
  ),
  meProfileRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiMeProfileRepositoryProvider),
  ),
  publicUserRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiPublicUserRepositoryProvider),
  ),
  accountDeletionRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiAccountDeletionRepositoryProvider),
  ),
  credentialSecurityRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiCredentialSecurityRepositoryProvider),
  ),
  loginSessionRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiLoginSessionRepositoryProvider),
  ),
  homeRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiHomeRepositoryProvider),
  ),
  threadCategoryCatalogRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadCategoryCatalogRepositoryProvider),
  ),
  moderationAppealRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiModerationAppealRepositoryProvider),
  ),
  momentDraftStoreProvider.overrideWith(
    (ref) => ref.watch(databaseMomentDraftStoreProvider),
  ),
  momentComposerOwnerResolverProvider.overrideWith((ref) {
    final repository = ref.watch(meProfileRepositoryProvider);
    return () async => (await repository.fetchMe()).id;
  }),
  momentRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiMomentRepositoryProvider),
  ),
  momentBookmarkRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiMomentBookmarkRepositoryProvider),
  ),
  notificationRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiNotificationRepositoryProvider),
  ),
  postRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiPostRepositoryProvider),
  ),
  postThreadContextLookupProvider.overrideWith((ref) {
    final repository = ref.watch(threadDetailRepositoryProvider);
    return (threadId) async {
      final detail = await repository.fetchThread(threadId);
      return PostThreadContext(
        isPrivate: detail.isPrivate,
        canManageThread: detail.canManageThread,
        supportsRpIdentity: detail.supportsRpIdentity,
        ownerId: detail.owner.id,
      );
    };
  }),
  reportRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiReportRepositoryProvider),
  ),
  searchHistoryStoreProvider.overrideWith(
    (ref) => SecureSearchHistoryStore(ref.watch(secureStorageProvider)),
  ),
  searchRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiSearchRepositoryProvider),
  ),
  bookmarkListRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiBookmarkListRepositoryProvider),
  ),
  postBookmarkActionBuilderProvider.overrideWithValue(postBookmarkAction),
  bookmarkNotesProvider.overrideWith(
    (ref) => SecureBookmarkNotes(ref.watch(secureStorageProvider)),
  ),
  postBookmarkRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiPostBookmarkRepositoryProvider),
  ),
  bookmarkFolderCatalogProvider.overrideWith(
    (ref, kind) => switch (kind) {
      BookmarkFolderContentKind.thread => ref.watch(
        apiBookmarkListRepositoryProvider,
      ),
      BookmarkFolderContentKind.moment => ref.watch(
        apiMomentBookmarkRepositoryProvider,
      ),
    },
  ),
  threadInteractionRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadInteractionRepositoryProvider),
  ),
  threadSubscriptionRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadSubscriptionRepositoryProvider),
  ),
  userRelationListRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiUserRelationListRepositoryProvider),
  ),
  userRelationRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiUserRelationRepositoryProvider),
  ),
  stickerRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiStickerRepositoryProvider),
  ),
  tagRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiTagRepositoryProvider),
  ),
  subthreadManagementRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiSubthreadManagementRepositoryProvider),
  ),
  threadDetailRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadDetailRepositoryProvider),
  ),
  threadIdentityRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadIdentityRepositoryProvider),
  ),
  identityProfilePostLookupProvider.overrideWith((ref) {
    final repository = ref.watch(postRepositoryProvider);
    return (postId) async {
      final post = await repository.fetchPost(postId);
      return post.isDeleted
          ? null
          : IdentityProfilePostTarget(id: post.id, threadId: post.threadId);
    };
  }),
  identityProfilePreviewBuilderProvider.overrideWithValue(
    ({required threadId, required postId, required onOpenPost}) =>
        PostIdentityProfilePreview(
          threadId: threadId,
          postId: postId,
          onOpenPost: onOpenPost,
        ),
  ),
  postDiscussionAuthorDirectoryProvider.overrideWith(
    (ref) => ref.watch(apiPostDiscussionAuthorDirectoryProvider),
  ),
  threadInvitationRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadInvitationRepositoryProvider),
  ),
  threadManagementRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadManagementRepositoryProvider),
  ),
  threadMemberManagementRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiThreadMemberManagementRepositoryProvider),
  ),
  walletRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiWalletRepositoryProvider),
  ),
  audioPlaybackProvider.overrideWith(
    (ref) => ref.watch(deviceAudioPlaybackProvider),
  ),
  audioDownloadProvider.overrideWith(
    (ref) => ref.watch(deviceAudioDownloadProvider),
  ),
  audioFilePickerProvider.overrideWith((ref) => const SystemAudioFilePicker()),
  audioUploadRepositoryProvider.overrideWith(
    (ref) => ref.watch(apiAudioUploadRepositoryProvider),
  ),
  avatarImagePickerPortProvider.overrideWith(
    (ref) => UnifiedImagePicker(ref.watch(photoSelectionCoordinatorProvider)),
  ),
  imageCropProcessorPortProvider.overrideWith(
    (ref) => ref.watch(imageCropProcessorProvider),
  ),
  profileCoverImagePickerPortProvider.overrideWith(
    (ref) => UnifiedImagePicker(ref.watch(photoSelectionCoordinatorProvider)),
  ),
  editorImagePickerPortProvider.overrideWith(
    (ref) => UnifiedImagePicker(ref.watch(photoSelectionCoordinatorProvider)),
  ),
  mediaUploadGatewayPortProvider.overrideWith(
    (ref) => ref.watch(mediaUploadGatewayAdapterProvider),
  ),
  mediaUploadSessionScopePortProvider.overrideWith(
    (ref) => ref.watch(sessionScopeProvider),
  ),
  appCapabilitiesProvider.overrideWith((ref) {
    final contract = ref.watch(
      startupControllerProvider.select((state) => state.contract),
    );
    return appCapabilitiesForContract(contract);
  }),
  profileCacheInvalidatorProvider.overrideWith((ref) {
    return (userId) {
      ref.invalidate(meProfileControllerProvider);
      ref.invalidate(userRelationListControllerProvider);
      final accountId = ref.read(sessionScopeProvider).accountId;
      if (accountId != null && accountId != userId) {
        ref.invalidate(publicUserControllerProvider(accountId));
      }
      if (userId != null) {
        ref.invalidate(publicUserControllerProvider(userId));
      }
    };
  }),
  visibilityCacheInvalidatorProvider.overrideWith((ref) {
    return () => invalidateVisibilityCaches(ref.container);
  }),
];

AppCapabilities appCapabilitiesForContract(ContractInfo? contract) {
  final version = RegExp(
    r'^5\.(\d+)\.\d+(?:[-+].+)?$',
  ).firstMatch(contract?.contractVersion ?? '');
  return AppCapabilities(
    readingAndMessages: (int.tryParse(version?.group(1) ?? '') ?? 0) >= 47,
    audioUpload: contract?.audioUpload,
    stickers: contract?.stickersEnabled ?? false,
    directMessages: contract?.directMessagesEnabled ?? false,
    pushNotifications: contract?.pushNotificationsEnabled ?? false,
    markdownAlignment: (contract?.markdownContractVersion ?? 0) >= 4,
    markdownImageAlignment: (contract?.markdownContractVersion ?? 0) >= 5,
    // 仅已知的单身份契约使用旧入口，集合请求失败不能触发降级。
    legacySingleThreadIdentity:
        contract?.contractVersion.startsWith('5.33.') ?? false,
    roleMentionsSupported: contract?.roleMentionsSupported ?? false,
    textFontSupported: contract?.textFontSupported ?? false,
    textFontV2Supported: contract?.textFontV2Supported ?? false,
    textFontV2WriteEnabled: contract?.textFontV2WriteEnabled ?? false,
    textFontWriteEnabled: contract?.textFontWriteEnabled ?? false,
    textColorSupported: contract?.textColorSupported ?? false,
    textColorWriteEnabled: contract?.textColorWriteEnabled ?? false,
    roleMentionsWriteEnabled: contract?.roleMentionsWriteEnabled ?? false,
    rpIdentityProfileSupported: contract?.rpIdentityProfileSupported ?? false,
  );
}
