import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/features/users/domain/profile_cover_models.dart';
import 'package:wenyousite_mobile/features/users/presentation/user_profile_header.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  for (final themeCase in [
    (name: '亮色', theme: AppTheme.light, golden: 'profile_header_360_light.png'),
    (name: '黑夜', theme: AppTheme.dark, golden: 'profile_header_360_dark.png'),
  ]) {
    testWidgets('${themeCase.name}经验条跟随等级文字色，进度和底轨保持独立', (tester) async {
      final dark = themeCase.theme.brightness == Brightness.dark;
      for (final level in [1, 3, 5, 6, 8, 9, 10]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: themeCase.theme,
            home: Scaffold(
              body: UserProfileHeader(
                username: '温柔测试员',
                level: level,
                levelProgress: .75,
                levelProgressLabel: '150 / 200 经验',
                stats: const [],
              ),
            ),
          ),
        );
        final finder = find.byType(LinearProgressIndicator);
        final progress = tester.widget<LinearProgressIndicator>(finder);
        final tier = dark
            ? WenyouDarkLevelContract.resolve(level)
            : WenyouLevelContract.resolve(level);
        expect(progress.color, tier!.foreground, reason: 'Lv.$level');
        expect(
          progress.backgroundColor,
          tester.element(finder).wenyouTokens.softPanel,
        );
        expect(progress.value, .75);
        expect(find.text('150 / 200 经验'), findsOneWidget);
        expect(find.text('Lv.$level'), findsOneWidget);
      }
    });

    testWidgets('个人资料在${themeCase.name}模式使用单层资料表面', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: themeCase.theme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: UserProfileHeader(
                  username: '无背景用户',
                  level: 2,
                  stats: [UserProfileStatItem(label: '关注', value: '0')],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final identity = find.byKey(const Key('profile-identity-without-cover'));
      expect(identity, findsOneWidget);
      expect(find.bySemanticsLabel('无背景用户 的主页背景图'), findsNothing);
      expect(tester.getSize(identity).height, lessThan(160));
      expect(find.text('无背景用户'), findsOneWidget);
      expect(find.byType(Card), findsNothing);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(UserProfileHeader),
        matchesGoldenFile('goldens/${themeCase.golden}'),
      );
    });
  }

  for (final themeCase in [
    (name: '亮色', theme: AppTheme.light, golden: 'profile_cover_360_light.png'),
    (name: '黑夜', theme: AppTheme.dark, golden: 'profile_cover_360_dark.png'),
  ]) {
    testWidgets('个人资料背景在${themeCase.name}模式以 2 比 1 展示并与头像重叠', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await _cacheProfileCover(tester);

      await tester.pumpWidget(
        MaterialApp(
          theme: themeCase.theme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: UserProfileHeader(
                  key: Key('profile-header'),
                  username: '温柔测试员',
                  level: 4,
                  profileCover: ProfileCoverModel(
                    web: ProfileCoverVariant(
                      url: 'https://cdn.example.com/cover-web.webp',
                    ),
                    mobile: ProfileCoverVariant(
                      url: 'https://cdn.example.com/cover-mobile.webp',
                    ),
                  ),
                  stats: [
                    UserProfileStatItem(label: '关注', value: '7'),
                    UserProfileStatItem(label: '粉丝', value: '9'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final header = find.byKey(const Key('profile-header'));
      final cover = find.descendant(
        of: header,
        matching: find.bySemanticsLabel('温柔测试员 的主页背景图'),
      );
      expect(cover, findsOneWidget);
      expect(tester.getSize(cover).width / tester.getSize(cover).height, 2);

      expect(
        find.descendant(of: header, matching: find.byType(Card)),
        findsNothing,
      );
      expect(tester.getTopLeft(cover).dy, tester.getTopLeft(header).dy);
      final avatar = find.byKey(const ValueKey('profile-avatar-温柔测试员'));
      expect(
        tester.getRect(avatar).top,
        lessThan(tester.getRect(cover).bottom),
      );
      expect(
        tester.getRect(avatar).bottom,
        greaterThan(tester.getRect(cover).bottom),
      );
      final name = tester.getRect(find.text('温柔测试员'));
      expect(
        name.top - tester.getRect(avatar).bottom,
        inInclusiveRange(8, 16),
        reason: '头像嵌入封面的部分不应继续占用昵称上方的布局空间',
      );
      expect(
        tester.getRect(find.byType(UserProfileStats)).bottom,
        lessThanOrEqualTo(name.top),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        header,
        matchesGoldenFile('goldens/${themeCase.golden}'),
      );
    });
  }
}

Future<void> _cacheProfileCover(WidgetTester tester) async {
  await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.teal, BlendMode.src);
    final picture = recorder.endRecording();
    final bitmap = await picture.toImage(16, 8);
    picture.dispose();
    const provider = CachedNetworkImageProvider(
      'https://cdn.example.com/cover-mobile.webp',
    );
    for (final image in <ImageProvider>[
      provider,
      ResizeImage.resizeIfNeeded(1200, 600, provider),
    ]) {
      final key = await image.obtainKey(ImageConfiguration.empty);
      PaintingBinding.instance.imageCache.putIfAbsent(
        key,
        () => OneFrameImageStreamCompleter(
          Future.value(ImageInfo(image: bitmap.clone())),
        ),
      );
    }
    bitmap.dispose();
  });
  addTearDown(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });
}
