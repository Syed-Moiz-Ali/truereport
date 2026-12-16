import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Initials for the identity avatar: first letters of the first two
/// name words (email-shaped names fall back to their first letter).
String profileInitials(String name) {
  final words = name
      .trim()
      .split(RegExp(r'[\s._-]+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) {
    return '';
  }
  if (words.length == 1) {
    return words.first[0].toUpperCase();
  }
  return '${words.first[0]}${words[1][0]}'.toUpperCase();
}

/// Identity card (T7): 56px initials avatar, served name at 20/26
/// semibold, served role label, workshop name when served. No
/// editable fields on this surface.
class ProfileIdentityCard extends StatelessWidget {
  const ProfileIdentityCard({
    required this.name,
    required this.roleLabel,
    required this.workshop,
    super.key,
  });

  final String name;
  final String roleLabel;
  final String workshop;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final initials = profileInitials(name);
    final avatarMark = initials.isEmpty ? '–' : initials;
    return TorqueSurface(
      key: const Key('profile-pass-card'),
      padding: const EdgeInsets.all(TorqueTokens.s20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: TorquePalette.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Center(
              // Scale down (never clip) so initials stay inside the
              // 56px circle at 200% text scale.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  avatarMark,
                  style: type.section
                      .copyWith(
                        color: TorquePalette.accent,
                        fontWeight: FontWeight.w700,
                      )
                      .tabular(),
                  maxLines: 1,
                ),
              ),
            ),
          ),
          const SizedBox(width: TorqueTokens.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  style: type.section.copyWith(fontSize: 20, height: 26 / 20),
                  maxLines: 2,
                ),
                if (roleLabel.trim().isNotEmpty) ...[
                  const SizedBox(height: TorqueTokens.s4),
                  Text(
                    roleLabel.trim(),
                    style: type.meta.copyWith(color: TorquePalette.muted),
                    maxLines: 2,
                  ),
                ],
                if (workshop.trim().isNotEmpty) ...[
                  const SizedBox(height: TorqueTokens.s8),
                  // Read-only assignment (management controls it): the chip
                  // has no selector or tap affordance.
                  Container(
                    key: const Key('profile-assigned-workshop'),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: TorqueTokens.s8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: TorquePalette.surfaceMuted,
                      borderRadius: BorderRadius.circular(
                        TorqueTokens.radiusPill,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.storefront_outlined,
                          size: 14,
                          color: TorquePalette.muted,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            workshop.trim(),
                            style: type.meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Loading placeholder for the identity card (session resolving).
class ProfileIdentitySkeleton extends StatelessWidget {
  const ProfileIdentitySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const TorqueSurface(
      key: Key('profile-pass-card'),
      padding: EdgeInsets.all(TorqueTokens.s20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TorqueSkeleton(width: 56, height: 56, radius: 28),
          SizedBox(width: TorqueTokens.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TorqueSkeleton(width: 180, height: 22),
                SizedBox(height: TorqueTokens.s8),
                TorqueSkeleton(width: 110, height: 16),
                SizedBox(height: TorqueTokens.s8),
                TorqueSkeleton(width: 150, height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
