import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../components/platform_shell_sheets.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../workshops/workshop_activity.dart';

const String _emptyMark = '—';

void _toastSnackBar(
  BuildContext context,
  String message, {
  bool error = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: error ? PtPalette.danger : PtPalette.accent,
      content: Text(message, style: const TextStyle(color: PtPalette.onAccent)),
    ),
  );
}

/// Platform profile hub at `/profile`: who you are, what you can change, and
/// where the admin destinations live — in that order.
///
/// Deliberately not a dashboard and with no page-level primary: this screen
/// has no create action, so there is no floating pill on phones either. The
/// identity hero replaces the page title (the rail/top strip already say
/// "Profile").
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  bool _seeding = false;

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  Future<void> _changePassword() async {
    final changed = await _showPasswordSheet(context);
    if (changed == true && mounted) {
      _toastSnackBar(
        context,
        ref.read(uiStringsProvider)(
          PlatformAdminKeys.pageProfilePasswordSuccess,
        ),
      );
    }
  }

  Future<void> _signOut() async {
    final strings = ref.read(uiStringsProvider);
    final confirmed = await _showSignOutSheet(context, strings);
    if (confirmed != true || !mounted) return;
    await ref.read(authControllerProvider.notifier).signOut();
    if (mounted) _navigate('/signin');
  }

  Future<void> _seedChecklist() async {
    final strings = ref.read(uiStringsProvider);
    final confirmed = await _showSeedSheet(context, strings);
    if (confirmed != true || !mounted) return;
    setState(() => _seeding = true);
    try {
      final result = await ref.read(platformConfigActionsProvider).seed();
      if (!mounted) return;
      _toastSnackBar(
        context,
        strings(PlatformAdminKeys.toastSeedSuccess, <String, Object?>{
          'created': result.created,
          'skipped': result.skipped,
        }),
      );
    } on Object {
      if (!mounted) return;
      _toastSnackBar(
        context,
        strings(PlatformAdminKeys.toastSeedFailed),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final canWrite =
        ref.watch(platformSubRoleProvider)?.canWritePlatform ?? false;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = width < PtBreakpoints.phone ? 16.0 : 24.0;

    return PtShell(
      currentRoute: '/profile',
      child: SingleChildScrollView(
        padding: EdgeInsetsDirectional.fromSTEB(
          horizontalPad,
          24,
          horizontalPad,
          32,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _IdentityHero(),
                const SizedBox(height: 24),
                _SectionLabel(
                  label: strings(PlatformAdminKeys.pageProfileAccount),
                ),
                const SizedBox(height: 10),
                _AccountCard(
                  onChangePassword: _changePassword,
                  onSignOut: _signOut,
                ),
                const SizedBox(height: 24),
                _SectionLabel(
                  label: strings(PlatformAdminKeys.pageProfilePreferences),
                ),
                const SizedBox(height: 10),
                const _PreferencesCard(),
                const SizedBox(height: 24),
                _SectionLabel(
                  label: strings(PlatformAdminKeys.pageProfileAdministration),
                ),
                const SizedBox(height: 10),
                _AdministrationCard(onNavigate: _navigate),
                if (canWrite) ...[
                  const SizedBox(height: 24),
                  _SectionLabel(
                    label: strings(PlatformAdminKeys.pageProfileAdvanced),
                  ),
                  const SizedBox(height: 10),
                  _AdvancedCard(seeding: _seeding, onSeed: _seedChecklist),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(label, style: context.ptType.eyebrow);
  }
}

/// Identity band: the person, nothing else. Sign out lives in the Account
/// card (last row), not on the hero.
class _IdentityHero extends ConsumerWidget {
  const _IdentityHero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final auth = ref.watch(authControllerProvider);
    final type = context.ptType;

    return PtSurface(
      tone: PtSurfaceTone.hero,
      child: auth.when(
        loading: () => const _HeroSkeleton(),
        error: (_, _) => Text(
          strings(CommonKeys.stateError),
          style: type.body.copyWith(color: PtPalette.onAccent),
        ),
        data: (session) {
          if (session == null) return const SizedBox.shrink();
          final name = session.user.displayName.trim();
          final email = session.user.email.trim();
          final initials = platformInitials(name);
          final avatar = Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: PtPalette.onAccent.withValues(alpha: 0.16),
              border: Border.all(
                color: PtPalette.onAccent.withValues(alpha: 0.3),
              ),
            ),
            child: initials.isEmpty
                ? const Icon(
                    Icons.person_rounded,
                    size: 28,
                    color: PtPalette.onAccent,
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      initials,
                      style: type.section.copyWith(
                        fontSize:
                            MediaQuery.textScalerOf(context).scale(1) >= 1.5
                            ? 16
                            : 22,
                        height: 26 / 22,
                        fontWeight: FontWeight.w700,
                        color: PtPalette.onAccent,
                      ),
                    ),
                  ),
          );
          final identity = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name.isEmpty
                    ? strings(PlatformAdminKeys.pageProfileTitle)
                    : name,
                style: type.page.copyWith(color: PtPalette.onAccent),
              ),
              if (email.isNotEmpty) ...[
                const SizedBox(height: 3),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    email,
                    style: type.meta.copyWith(
                      color: PtPalette.onAccent.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              PtPill(
                label: platformRoleLabel(strings, session),
                tone: PtTone.neutral,
                showDot: false,
              ),
            ],
          );
          return LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 560) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [avatar, const SizedBox(height: 16), identity],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  avatar,
                  const SizedBox(width: 18),
                  Expanded(child: identity),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _HeroSkeleton extends StatelessWidget {
  const _HeroSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const avatar = PtSkeleton(width: 64, height: 64, radius: 32);
        const lines = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            PtSkeleton(width: 200, height: 26, radius: 8),
            SizedBox(height: 8),
            PtSkeleton(width: 160, height: 14, radius: 7),
          ],
        );
        if (constraints.maxWidth < 560) {
          return const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [avatar, SizedBox(height: 16), lines],
          );
        }
        return const Row(
          children: [
            avatar,
            SizedBox(width: 18),
            Expanded(child: lines),
          ],
        );
      },
    );
  }
}

/// Shared section card chrome: white PtSurface, hairline-separated rows.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PtSurface(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PtShape.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

const Widget _hairline = Divider(
  height: 1,
  thickness: 1,
  color: PtPalette.border,
);

/// Label on the left, value beside it, optional control at the end. Values
/// wrap (never ellipsize); empty values render an em dash. The password row
/// instead measures how many mask bullets fit its share of the row, so the
/// mask stays on exactly one line at every width and text scale.
class _FactRow extends StatelessWidget {
  const _FactRow({
    required this.label,
    required this.value,
    this.trailing,
    this.ltrValue = false,
    this.passwordMask = false,
  });

  final String label;
  final String value;
  final Widget? trailing;
  final bool ltrValue;
  final bool passwordMask;

  double _textWidth(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    return painter.width;
  }

  /// Whether the trailing button must drop below the mask. The mask is
  /// measured against whatever width the row leaves it; when fewer than
  /// three bullets would fit (390px at 200% scale, where the 150px label
  /// column and the scaled-up button consume nearly the whole row), the
  /// button stacks underneath so the mask gets the full row width instead
  /// of a clipped sliver. At widths where a readable mask fits beside the
  /// button, the row stays inline.
  bool _maskNeedsStackedButton(
    BuildContext context,
    double maxWidth,
    TextStyle valueStyle,
  ) {
    final button = trailing;
    if (button is! PtButton) return false;
    final buttonStyle = context.ptType.body.copyWith(
      fontWeight: FontWeight.w600,
    );
    final buttonWidth =
        _textWidth(context, button.label, buttonStyle) +
        36 +
        (button.busy
            ? 24
            : button.icon != null
            ? 26
            : 0);
    final maskText = value.isEmpty ? _emptyMark : value;
    final bullet = String.fromCharCode(maskText.runes.first);
    final unitWidth = _textWidth(context, bullet, valueStyle);
    if (unitWidth <= 0) return false;
    final remaining = maxWidth - 150 - 12 - 12 - buttonWidth;
    return (remaining / unitWidth).floor() < 3;
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final valueStyle = type.body.copyWith(fontWeight: FontWeight.w600);
    final valueText = passwordMask
        ? _PasswordMaskText(
            mask: value.isEmpty ? _emptyMark : value,
            style: valueStyle,
          )
        : Text(value.isEmpty ? _emptyMark : value, style: valueStyle);
    final labelWidget = SizedBox(
      width: 150,
      child: Text(label, style: type.meta),
    );
    final valueExpanded = Expanded(
      child: ltrValue
          ? Directionality(textDirection: TextDirection.ltr, child: valueText)
          : valueText,
    );
    Widget row({required bool withTrailing}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        labelWidget,
        const SizedBox(width: 12),
        valueExpanded,
        if (withTrailing && trailing != null) ...[
          const SizedBox(width: 12),
          trailing!,
        ],
      ],
    );
    final Widget content;
    if (!passwordMask || trailing == null) {
      content = row(withTrailing: true);
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          if (!_maskNeedsStackedButton(
            context,
            constraints.maxWidth,
            valueStyle,
          )) {
            return row(withTrailing: true);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  labelWidget,
                  const SizedBox(width: 12),
                  valueExpanded,
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: trailing!,
              ),
            ],
          );
        },
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      child: content,
    );
  }
}

/// Password mask that never wraps: it measures one bullet at the active
/// [style] and text scale, keeps as many bullets as fit the width the row
/// actually grants (never more than the localized mask carries), and renders
/// that many on a single line. At 200% scale on a phone the granted width
/// shrinks, so fewer bullets show instead of the string breaking mid-mask.
class _PasswordMaskText extends StatelessWidget {
  const _PasswordMaskText({required this.mask, required this.style});

  final String mask;
  final TextStyle style;

  String _fitMask(BuildContext context, double availableWidth) {
    if (mask.isEmpty) return _emptyMark;
    final bullet = String.fromCharCode(mask.runes.first);
    final maxCount = mask.runes.length;
    if (!availableWidth.isFinite || availableWidth <= 0) return bullet;
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    double widthOf(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      return painter.width;
    }

    final unitWidth = widthOf(bullet);
    if (unitWidth <= 0) return mask;
    var count = (availableWidth / unitWidth).floor().clamp(1, maxCount);
    // Verify the whole candidate string, not just the per-bullet estimate,
    // so rounding/kerning can never push the mask onto a second line.
    while (count > 1 && widthOf(bullet * count) > availableWidth) {
      count--;
    }
    return bullet * count;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Text(
          key: const Key('profile-password-mask'),
          _fitMask(context, constraints.maxWidth),
          style: style,
          maxLines: 1,
          softWrap: false,
        );
      },
    );
  }
}

/// The account list: read-only facts, the password action, and sign out as
/// the last row.
class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.onChangePassword, required this.onSignOut});

  final VoidCallback onChangePassword;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final auth = ref.watch(authControllerProvider).value;
    final name = auth?.user.displayName.trim() ?? '';
    final email = auth?.user.email.trim() ?? '';
    final role = auth == null ? '' : platformRoleLabel(strings, auth);
    return _ProfileCard(
      children: [
        _FactRow(
          label: strings(PlatformAdminKeys.pageProfileFieldName),
          value: name.isEmpty
              ? strings(PlatformAdminKeys.pageProfileTitle)
              : name,
        ),
        _hairline,
        _FactRow(
          label: strings(PlatformAdminKeys.pageProfileFieldEmail),
          value: email,
          ltrValue: true,
        ),
        _hairline,
        _FactRow(
          label: strings(PlatformAdminKeys.pageProfileFieldRole),
          value: role,
        ),
        _hairline,
        _FactRow(
          label: strings(PlatformAdminKeys.pageProfileFieldPassword),
          value: strings(PlatformAdminKeys.pageProfilePasswordMasked),
          passwordMask: true,
          trailing: PtButton(
            key: const Key('profile-change-password'),
            label: strings(PlatformAdminKeys.pageProfileChangePassword),
            variant: PtButtonVariant.tonal,
            onPressed: onChangePassword,
          ),
        ),
        _hairline,
        Material(
          key: const Key('profile-sign-out'),
          color: Colors.transparent,
          child: InkWell(
            onTap: onSignOut,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.logout_rounded,
                    size: 18,
                    color: PtPalette.danger,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    strings(CommonKeys.buttonSignOut),
                    style: context.ptType.body.copyWith(
                      color: PtPalette.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PreferencesCard extends ConsumerWidget {
  const _PreferencesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    // L4-01: the selector offers only the organisation subset (all bundled
    // languages when no scope is known) and always shows a valid code.
    final scope = ref.watch(bundledLanguageScopeProvider);
    final languages = bundledLanguagesFor(scope.allowedCodes);
    final active = bundledEffectiveCode(
      ref.watch(platformBundledLocaleProvider),
      allowedCodes: scope.allowedCodes,
      defaultCode: scope.defaultCode,
    );
    final current = languages.where((item) => item.code == active).firstOrNull;
    final direction = (current?.isRtl ?? false)
        ? strings(PlatformAdminKeys.pageProfileDirectionRtl)
        : strings(PlatformAdminKeys.pageProfileDirectionLtr);

    Widget languageBlock;
    if (languages.length > 1) {
      languageBlock = Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 150,
              child: Text(
                strings(PlatformAdminKeys.pageProfileFieldLanguage),
                style: type.meta,
              ),
            ),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const Key('profile-language'),
                value: languages.any((item) => item.code == active)
                    ? active
                    : null,
                isDense: true,
                style: type.body.copyWith(fontWeight: FontWeight.w600),
                icon: const Icon(
                  Icons.expand_more_rounded,
                  size: 20,
                  color: PtPalette.muted,
                ),
                items: [
                  for (final language in languages)
                    DropdownMenuItem<String>(
                      value: language.code,
                      child: Text(
                        language.nativeName.isEmpty
                            ? language.code.toUpperCase()
                            : language.nativeName,
                      ),
                    ),
                ],
                onChanged: (code) async {
                  if (code == null || code == active) return;
                  // Persists locally and syncs best-effort; never throws.
                  await ref
                      .read(platformBundledLocaleProvider.notifier)
                      .setLanguage(code);
                },
              ),
            ),
          ],
        ),
      );
    } else {
      languageBlock = _FactRow(
        label: strings(PlatformAdminKeys.pageProfileFieldLanguage),
        value: current?.nativeName.isNotEmpty == true
            ? current!.nativeName
            : active.toUpperCase(),
      );
    }

    return _ProfileCard(
      children: [
        languageBlock,
        _hairline,
        _FactRow(
          label: strings(PlatformAdminKeys.pageProfileFieldDirection),
          value: direction,
        ),
      ],
    );
  }
}

class _AdministrationCard extends ConsumerWidget {
  const _AdministrationCard({required this.onNavigate});

  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final languages = ref.watch(platformLanguagesProvider);
    final audit = ref.watch(auditEventsProvider);
    final health = ref.watch(configHealthProvider);
    final pendingApprovals = ref.watch(
      masterTemplatesByStatusProvider('PENDING_APPROVAL'),
    );
    final localeName = Localizations.localeOf(context).toString();
    final canWrite =
        ref.watch(platformSubRoleProvider)?.canWritePlatform ?? false;

    return _ProfileCard(
      children: [
        if (canWrite) ...[
          _NavRow(
            navKey: const Key('profile-nav-platform-admins'),
            icon: Icons.admin_panel_settings_outlined,
            title: strings(PlatformAdminKeys.pageProfilePlatformAdmins),
            route: '/profile/admins',
            onNavigate: onNavigate,
          ),
          _hairline,
          _NavRow(
            navKey: const Key('profile-nav-approvals'),
            icon: Icons.fact_check_outlined,
            title: strings(PlatformAdminKeys.approvalsTitle),
            route: '/checklist/templates?status=PENDING_APPROVAL',
            onNavigate: onNavigate,
            chipLabel: pendingApprovals.maybeWhen(
              data: (list) => list.isEmpty
                  ? null
                  : strings(
                      PlatformAdminKeys.approvalsPendingCount,
                      <String, Object?>{'count': '${list.length}'},
                    ),
              orElse: () => null,
            ),
            chipTone: PtTone.warning,
          ),
          _hairline,
          _NavRow(
            navKey: const Key('profile-nav-languages'),
            icon: Icons.translate_rounded,
            title: strings(PlatformAdminKeys.sectionLanguagesCoverage),
            route: '/profile/languages',
            onNavigate: onNavigate,
            meta: languages.maybeWhen(
              data: (list) {
                final names = list
                    .where((item) => item.isLive)
                    .map((item) => item.nativeName)
                    .where((name) => name.isNotEmpty)
                    .join(' · ');
                return names.isEmpty ? null : names;
              },
              orElse: () => null,
            ),
            chipLabel: languages.maybeWhen(
              data: (list) {
                if (list.isEmpty) return null;
                final live = list.where((item) => item.isLive).length;
                final setup = list.where((item) => item.isInSetup).length;
                return strings(
                  PlatformAdminKeys.sidebarLanguagesStatus,
                  <String, Object?>{'live': '$live', 'setup': '$setup'},
                );
              },
              orElse: () => null,
            ),
            chipTone: PtTone.success,
          ),
        ],
        if (canWrite) ...[
          _hairline,
          _NavRow(
            navKey: const Key('profile-nav-translations'),
            icon: Icons.rate_review_outlined,
            title: strings(PlatformAdminKeys.translationReviewDeskTitle),
            route: '/configuration/translations',
            onNavigate: onNavigate,
          ),
          _hairline,
          _NavRow(
            navKey: const Key('profile-nav-option-sets'),
            icon: Icons.account_tree_outlined,
            title: strings(PlatformAdminKeys.tabChecklistOptionSets),
            route: '/checklist/option-sets',
            onNavigate: onNavigate,
          ),
        ],
        _hairline,
        _NavRow(
          navKey: const Key('profile-nav-audit'),
          icon: Icons.policy_outlined,
          title: strings(PlatformAdminKeys.settingsAuditTitle),
          route: '/audit-log',
          onNavigate: onNavigate,
          meta: audit.maybeWhen(
            data: (events) {
              if (events.isEmpty) return null;
              final latest = events.first;
              return '${auditActionLabel(strings, latest.action)} · '
                  '${auditTimestampLabel(latest.occurredAt, localeName)}';
            },
            orElse: () => null,
          ),
          chipLabel: audit.maybeWhen(
            data: (events) {
              if (events.isEmpty) {
                return strings(PlatformAdminKeys.settingsAuditNoEvents);
              }
              // The API caps the page at 5000 rows: a full page is "5000+".
              final capped = events.length >= 5000;
              return strings(
                capped
                    ? PlatformAdminKeys.settingsAuditEventsCountCapped
                    : PlatformAdminKeys.settingsAuditEventsCount,
                <String, Object?>{'count': '${events.length}'},
              );
            },
            orElse: () => null,
          ),
          chipTone: PtTone.success,
          emptyChipTone: PtTone.neutral,
          emptyChip: audit.maybeWhen(
            data: (events) => events.isEmpty,
            orElse: () => false,
          ),
        ),
        _hairline,
        _NavRow(
          navKey: const Key('profile-nav-health'),
          icon: Icons.health_and_safety_outlined,
          title: strings(PlatformAdminKeys.pageHealthTitle),
          route: '/checklist/health',
          onNavigate: onNavigate,
          meta: health.maybeWhen(
            data: (data) {
              final issues = data.checks.where((check) => !check.ok).length;
              if (issues == 0) return null;
              final first = data.checks.firstWhere((check) => !check.ok);
              return first.messageEn.isNotEmpty
                  ? first.messageEn
                  : humanizeAuditCode(first.code);
            },
            orElse: () => null,
          ),
          chipLabel: health.maybeWhen(
            data: (data) {
              final issues = data.checks.where((check) => !check.ok).length;
              if (issues == 0) {
                return strings(CommonKeys.statusHealthy);
              }
              return strings(
                issues == 1
                    ? PlatformAdminKeys.pageProfileHealthIssue
                    : PlatformAdminKeys.pageProfileHealthIssues,
                <String, Object?>{'count': '$issues'},
              );
            },
            orElse: () => null,
          ),
          chipTone: PtTone.success,
          issuesChipTone: PtTone.warning,
          healthIssues: health.maybeWhen(
            data: (data) => data.checks.where((check) => !check.ok).length,
            orElse: () => -1,
          ),
        ),
      ],
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.navKey,
    required this.icon,
    required this.title,
    required this.route,
    required this.onNavigate,
    this.meta,
    this.chipLabel,
    this.chipTone = PtTone.success,
    this.emptyChipTone,
    this.emptyChip = false,
    this.issuesChipTone,
    this.healthIssues = -1,
  });

  final Key navKey;
  final IconData icon;
  final String title;
  final String route;
  final ValueChanged<String> onNavigate;
  final String? meta;
  final String? chipLabel;
  final PtTone chipTone;
  final PtTone? emptyChipTone;
  final bool emptyChip;
  final PtTone? issuesChipTone;
  final int healthIssues;

  PtTone get _effectiveTone {
    if (emptyChip && emptyChipTone != null) return emptyChipTone!;
    if (healthIssues > 0 && issuesChipTone != null) return issuesChipTone!;
    return chipTone;
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      label: meta == null || meta!.isEmpty ? title : '$title, $meta',
      child: Material(
        key: navKey,
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onNavigate(route),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: PtPalette.accentSoft,
                    borderRadius: BorderRadius.circular(PtShape.control),
                  ),
                  child: Icon(icon, size: 18, color: PtPalette.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: type.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (meta != null && meta!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(meta!, style: type.meta),
                      ],
                    ],
                  ),
                ),
                if (chipLabel != null) ...[
                  const SizedBox(width: 12),
                  PtPill(
                    label: chipLabel!,
                    tone: _effectiveTone,
                    showDot: false,
                  ),
                ],
                const SizedBox(width: 6),
                Icon(
                  isRtl
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  size: 20,
                  color: PtPalette.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdvancedCard extends ConsumerWidget {
  const _AdvancedCard({required this.seeding, required this.onSeed});

  final bool seeding;
  final VoidCallback onSeed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    return _ProfileCard(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final copy = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    strings(PlatformAdminKeys.settingsMaintenanceTitle),
                    style: type.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings(PlatformAdminKeys.settingsMaintenanceBody),
                    style: type.meta,
                  ),
                ],
              );
              final button = PtButton(
                key: const Key('profile-seed'),
                label: strings(PlatformAdminKeys.buttonSeedLoadDefault),
                icon: Icons.cloud_download_outlined,
                variant: PtButtonVariant.ghost,
                busy: seeding,
                onPressed: seeding ? null : onSeed,
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [copy, const SizedBox(height: 12), button],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: copy),
                  const SizedBox(width: 20),
                  button,
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ sheets

Future<bool> _showSignOutSheet(BuildContext context, UiStrings strings) async {
  final confirmed = await showPtModal<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: PtSheet(
          key: const Key('profile-signout-sheet'),
          title: strings(CommonKeys.buttonSignOut),
          trailing: PtIconButton(
            icon: Icons.close_rounded,
            semanticLabel: strings(CommonKeys.buttonClose),
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings(PlatformAdminKeys.profileSignOutConfirmBody),
                style: sheetContext.ptType.body,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  PtButton(
                    key: const Key('profile-signout-cancel'),
                    label: strings(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                  ),
                  PtButton(
                    key: const Key('profile-signout-confirm'),
                    label: strings(CommonKeys.buttonSignOut),
                    variant: PtButtonVariant.danger,
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return confirmed == true;
}

Future<bool> _showSeedSheet(BuildContext context, UiStrings strings) async {
  final confirmed = await showPtModal<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: PtSheet(
          key: const Key('profile-seed-sheet'),
          title: strings(PlatformAdminKeys.settingsMaintenanceTitle),
          trailing: PtIconButton(
            icon: Icons.close_rounded,
            semanticLabel: strings(CommonKeys.buttonClose),
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings(PlatformAdminKeys.dialogSeedConfirm),
                style: sheetContext.ptType.body,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  PtButton(
                    key: const Key('profile-seed-cancel'),
                    label: strings(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                  ),
                  PtButton(
                    key: const Key('profile-seed-confirm'),
                    label: strings(PlatformAdminKeys.pageProfileSeedConfirm),
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return confirmed == true;
}

/// Self-service password change for the signed-in platform admin.
///
/// The server verifies the current password and revokes the other sessions, so
/// this is the safe replacement for sharing a password. Returns `true` when the
/// password actually changed. No 2FA anywhere on this screen.
Future<bool?> _showPasswordSheet(BuildContext context) {
  return showPtModal<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: const _PasswordSheetContent(),
      ),
    ),
  );
}

class _PasswordSheetContent extends ConsumerStatefulWidget {
  const _PasswordSheetContent();

  @override
  ConsumerState<_PasswordSheetContent> createState() =>
      _PasswordSheetContentState();
}

class _PasswordSheetContentState extends ConsumerState<_PasswordSheetContent> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _busy = false;
  String? _errorCode;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _errorCode = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() => _errorCode = failure.code);
    } on Object {
      if (!mounted) return;
      setState(() => _errorCode = 'GENERIC');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _passwordField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
    required String? Function(String?) validator,
    String? helperText,
    bool autofocus = false,
    TextInputAction? textInputAction,
    ValueChanged<String>? onFieldSubmitted,
  }) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: type.meta.copyWith(
            color: PtPalette.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          key: fieldKey,
          controller: controller,
          autofocus: autofocus,
          obscureText: true,
          textInputAction: textInputAction,
          onFieldSubmitted: onFieldSubmitted,
          validator: validator,
          style: type.body,
          decoration: InputDecoration(
            helperText: helperText,
            helperStyle: type.micro,
            filled: true,
            fillColor: PtPalette.card,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(PtShape.field),
              borderSide: const BorderSide(color: PtPalette.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(PtShape.field),
              borderSide: const BorderSide(color: PtPalette.focus, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(PtShape.field),
              borderSide: const BorderSide(color: PtPalette.danger),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(PtShape.field),
              borderSide: const BorderSide(color: PtPalette.danger, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final error = _errorText(strings);
    return PtSheet(
      title: strings(PlatformAdminKeys.pageProfilePasswordTitle),
      trailing: PtIconButton(
        icon: Icons.close_rounded,
        semanticLabel: strings(CommonKeys.buttonClose),
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
      ),
      child: Flexible(
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _passwordField(
                  fieldKey: const Key('profile-password-current'),
                  controller: _current,
                  autofocus: true,
                  label: strings(PlatformAdminKeys.pageProfilePasswordCurrent),
                  validator: (value) => (value == null || value.isEmpty)
                      ? strings(PlatformAdminKeys.pageProfilePasswordRequired)
                      : null,
                ),
                const SizedBox(height: 14),
                _passwordField(
                  fieldKey: const Key('profile-password-new'),
                  controller: _next,
                  label: strings(PlatformAdminKeys.pageProfilePasswordNew),
                  helperText: strings(
                    PlatformAdminKeys.pageProfilePasswordRule,
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return strings(
                        PlatformAdminKeys.pageProfilePasswordRequired,
                      );
                    }
                    if (!_meetsPolicy(value)) {
                      return strings(
                        PlatformAdminKeys.pageProfilePasswordPolicy,
                      );
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _passwordField(
                  fieldKey: const Key('profile-password-confirm'),
                  controller: _confirm,
                  label: strings(PlatformAdminKeys.pageProfilePasswordConfirm),
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  validator: (value) => value == _next.text
                      ? null
                      : strings(PlatformAdminKeys.pageProfilePasswordMismatch),
                ),
                if (error != null) ...[
                  const SizedBox(height: 14),
                  PtBanner(
                    key: const Key('profile-password-error'),
                    tone: PtTone.danger,
                    message: error,
                  ),
                ],
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    PtButton(
                      key: const Key('profile-password-cancel'),
                      label: strings(CommonKeys.buttonCancel),
                      variant: PtButtonVariant.ghost,
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                    PtButton(
                      key: const Key('profile-password-submit'),
                      label: strings(
                        PlatformAdminKeys.pageProfilePasswordSubmit,
                      ),
                      busy: _busy,
                      onPressed: _busy ? null : _submit,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _errorText(UiStrings strings) {
    // Server failure codes map to plain copy; they are not lifecycle states.
    return switch (_errorCode) {
      // gate-allow: behaviour
      'PASSWORD_CURRENT_INVALID' => strings(
        PlatformAdminKeys.pageProfilePasswordCurrentInvalid,
      ),
      // gate-allow: behaviour
      'PASSWORD_UNCHANGED' => strings(
        PlatformAdminKeys.pageProfilePasswordUnchanged,
      ),
      // gate-allow: behaviour
      'PASSWORD_POLICY_VIOLATION' => strings(
        PlatformAdminKeys.pageProfilePasswordPolicy,
      ),
      // gate-allow: behaviour
      'GENERIC' => strings(PlatformAdminKeys.pageProfilePasswordFailed),
      _ => null,
    };
  }
}

/// Mirrors the server policy: 12-128 chars, upper + lower + digit + symbol.
bool _meetsPolicy(String value) {
  if (value.length < 12 || value.length > 128) return false;
  var upper = false;
  var lower = false;
  var digit = false;
  var special = false;
  for (final code in value.codeUnits) {
    final char = String.fromCharCode(code);
    if (char.toLowerCase() != char) {
      upper = true;
    } else if (char.toUpperCase() != char) {
      lower = true;
    } else if (code >= 0x30 && code <= 0x39) {
      digit = true;
    } else {
      special = true;
    }
  }
  return upper && lower && digit && special;
}
