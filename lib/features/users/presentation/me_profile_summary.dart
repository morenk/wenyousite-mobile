import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/features/users/domain/me_profile_models.dart';
import 'package:wenyousite_mobile/features/users/presentation/user_profile_header.dart';
import 'package:wenyousite_mobile/features/wallet/domain/wallet_models.dart';

class MeProfileSummary extends StatelessWidget {
  const MeProfileSummary({
    required this.profile,
    required this.balance,
    super.key,
  });
  final MeProfileModel profile;
  final String? balance;

  @override
  Widget build(BuildContext context) => UserProfileHeader(
    key: const Key('me-profile-header'),
    onEdit: () => context.pushNamed(AppRouteNames.meEdit),
    username: profile.username,
    avatarUrl: profile.avatarUrl,
    profileCover: profile.profileCover,
    level: profile.level,
    bio: profile.bio,
    levelProgress: profile.levelProgress,
    levelProgressLabel: profile.nextLevelExperience == null
        ? '已达到当前最高等级'
        : '升级还差 ${math.max(0, profile.nextLevelExperience! - profile.experience)} 经验',
    stats: [
      UserProfileStatItem(
        key: const Key('me-open-following'),
        label: '关注',
        value: formatWenyouCompactCount(profile.followingCount),
        semanticValue: '${profile.followingCount}',
        onTap: () => context.pushNamed('me-following'),
      ),
      UserProfileStatItem(
        key: const Key('me-open-followers'),
        label: '粉丝',
        value: formatWenyouCompactCount(profile.followerCount),
        semanticValue: '${profile.followerCount}',
        onTap: () => context.pushNamed('me-followers'),
      ),
      UserProfileStatItem(
        key: const Key('me-open-balance'),
        label: '温油',
        value: balance == null ? '—' : '${WenyouAmount.format(balance!)} 升',
        onTap: () => context.pushNamed('wallet'),
      ),
    ],
  );
}
