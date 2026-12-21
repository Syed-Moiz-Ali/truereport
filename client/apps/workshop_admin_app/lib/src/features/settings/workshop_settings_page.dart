import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/tenant_switcher.dart';
import 'package:workshop_admin_app/src/features/settings/billing/settings_billing_card.dart';
import 'package:workshop_admin_app/src/features/settings/branch_settings_card.dart';
import 'package:workshop_admin_app/src/features/settings/creation_settings_card.dart';
import 'package:workshop_admin_app/src/features/settings/org_settings_card.dart';
import 'package:workshop_admin_app/src/features/settings/settings_integrations_card.dart';
import 'package:workshop_admin_app/src/features/settings/settings_scope_header.dart';
import 'package:workshop_admin_app/src/features/settings/settings_sections.dart';
import 'package:workshop_admin_app/src/features/settings/support/support_settings_card.dart';
import 'package:workshop_admin_app/src/features/staff/staff_form_rules.dart';
import 'package:workshop_admin_app/src/features/staff/staff_helpers.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Workshop Settings ("The Bench") at `/workshop/settings`.
///
/// M4-06 (W-G10) splits the surface into scopes: the Organisation section for
/// organisation roles (brand summary read-only, billing entry for OWNER/ADMIN)
/// and the Branch section for branch settings (creation switch, delivery
/// readiness - WORKSHOP_ADMIN only, the server's write role). Account,
/// language and session stay personal below the split. The route is
/// unchanged, so every old settings link keeps resolving; the default
/// content follows the signed-in role.
class WorkshopSettingsPage extends ConsumerWidget {
  const WorkshopSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final width = MediaQuery.sizeOf(context).width;
    final session = ref.watch(authControllerProvider).value;

    final displayName = session?.user.displayName.trim() ?? '';
    final email = session?.user.email.trim() ?? '';
    // Active org and branch, never the first membership (M1-06 tenant key).
    final orgName = activeOrganisationName(session);
    final branchName = activeWorkshopName(session);
    final branchTimezone = activeWorkshopTimezone(session);
    final orgRole = activeOrgRole(session);
    final accountName = displayName.isEmpty
        ? t(WorkshopAdminKeys.roleWorkshopAdmin)
        : displayName;
    final roleLabel = session == null
        ? t(CommonKeys.roleWorkshopAdmin)
        : workshopRoleLabel(t, session.role);

    // M4-06 scope visibility (settings_sections.dart): the org section only
    // for BRANDING_VIEW roles, branch write controls only for the branch role
    // the server authorises.
    final showOrg = canViewOrgSettings(session);
    final showBranch = canViewBranchSettings(session);
    final editBranch = canEditBranchSettings(session);

    final recordPlate = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _SettingsRecordPlate(
          orgName: orgName,
          branchName: branchName,
          branchTimezone: branchTimezone,
          orgRole: orgRole,
          personName: accountName,
          email: email,
          roleLabel: roleLabel,
        ),
        const TenantSwitcher(),
      ],
    );

    final workingColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showOrg) ...[
          SettingsScopeHeader(
            key: const Key('settings-org-section'),
            icon: Icons.apartment,
            title: orgName.isEmpty ? _orgScopeFallback(t, orgRole) : orgName,
            subtitle: orgName.isEmpty ? null : _orgScopeFallback(t, orgRole),
          ),
          const OrgSettingsCard(),
          const SettingsBillingCard(),
          const SettingsIntegrationsCard(),
          const SizedBox(height: 24),
        ],
        if (showBranch) ...[
          SettingsScopeHeader(
            key: const Key('settings-branch-section'),
            icon: Icons.storefront_outlined,
            title: t(WorkshopAdminKeys.wsBranch),
            // The plate already names the branch for branch-only sessions;
            // the subtitle only disambiguates when an org section sits above.
            subtitle: showOrg && branchName.isNotEmpty ? branchName : null,
          ),
          if (editBranch) ...[
            const CreationSettingsCard(),
            const _SettingsDeliveryCard(),
          ] else
            const BranchSettingsCard(),
          const SizedBox(height: 24),
        ],
        SettingsScopeHeader(
          key: const Key('settings-account-section'),
          icon: Icons.person_outline,
          title: t(WorkshopAdminKeys.settingsAccount),
        ),
        const SizedBox(height: 12),
        const _SettingsLanguageCard(),
        const SizedBox(height: 16),
        const _SettingsPasswordCard(),
        const SizedBox(height: 16),
        const SupportSettingsCard(),
        const SizedBox(height: 16),
        _SettingsSessionCard(
          onSignOut: () => ref.read(authControllerProvider.notifier).signOut(),
        ),
      ],
    );

    return Material(
      type: MaterialType.transparency,
      child: CustomScrollView(
        key: const Key('settings-screen'),
        slivers: [
          SliverPadding(
            padding: context.gutter.add(
              const EdgeInsetsDirectional.symmetric(vertical: 24),
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      t(WorkshopAdminKeys.settings),
                      style: type.pageFor(width).copyWith(color: WsPalette.ink),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t(WorkshopAdminKeys.settingsSubtitle),
                    style: type.body.copyWith(color: WsPalette.muted),
                  ),
                  const SizedBox(height: 24),
                  if (width >= WsBreakpoints.tablet)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 4, child: recordPlate),
                        const SizedBox(width: 24),
                        Expanded(flex: 8, child: workingColumn),
                      ],
                    )
                  else ...[
                    recordPlate,
                    const SizedBox(height: 16),
                    workingColumn,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRecordPlate extends StatelessWidget {
  const _SettingsRecordPlate({
    required this.orgName,
    required this.branchName,
    required this.branchTimezone,
    required this.orgRole,
    required this.personName,
    required this.email,
    required this.roleLabel,
  });

  final String orgName;
  final String branchName;
  final String branchTimezone;
  final Role? orgRole;
  final String personName;
  final String email;
  final String roleLabel;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final initials = _initials(personName);
    // W-G10: the plate names the active organisation and branch instead of
    // assuming exactly one workshop. A branch-only session keeps the branch
    // as the title with the workshop label.
    final hasOrg = orgName.isNotEmpty;
    final title = hasOrg
        ? orgName
        : (branchName.isEmpty
              ? t(WorkshopAdminKeys.workshopAdminTitle)
              : branchName);
    final scopeLabel = orgRole == null
        ? t(WorkshopAdminKeys.settingsWorkshop)
        : workshopRoleLabel(t, orgRole!);

    return WsSurface(
      key: const Key('settings-record-plate'),
      tone: WsSurfaceTone.hero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: WsPalette.card.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasOrg ? Icons.apartment : Icons.storefront_outlined,
                  color: WsPalette.card,
                  size: 20,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  scopeLabel.toUpperCase(),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.meta.copyWith(
                    color: WsPalette.card.withValues(alpha: 0.72),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(title, style: type.recordTitle.copyWith(color: WsPalette.card)),
          if (hasOrg && branchName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.storefront_outlined,
                  size: 14,
                  color: WsPalette.card.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    branchName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.meta.copyWith(
                      color: WsPalette.card.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (branchTimezone.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.schedule,
                  size: 14,
                  color: WsPalette.card.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    branchTimezone,
                    key: const Key('settings-branch-timezone'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.meta.copyWith(
                      color: WsPalette.card.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Container(height: 1, color: WsPalette.card.withValues(alpha: 0.18)),
          const SizedBox(height: 18),
          Text(
            t(WorkshopAdminKeys.settingsAccount).toUpperCase(),
            style: type.meta.copyWith(
              color: WsPalette.card.withValues(alpha: 0.72),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (initials.isNotEmpty) ...[
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: WsPalette.card.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initials,
                    style: type.meta.copyWith(
                      color: WsPalette.card,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      personName,
                      style: type.cardTitle.copyWith(color: WsPalette.card),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        wsLtr(email),
                        style: type.meta.copyWith(
                          color: WsPalette.card.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 10,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: WsPalette.card.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(WsShape.pill),
            ),
            child: Text(
              roleLabel,
              style: type.meta.copyWith(
                color: WsPalette.card,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsLanguageCard extends ConsumerWidget {
  const _SettingsLanguageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    // L4-01: the organisation subset only (all bundled languages when no
    // scope is known) with a never-blank effective selection.
    final scope = ref.watch(bundledLanguageScopeProvider);
    final activeLanguage = bundledEffectiveCode(
      ref.watch(workshopBundledLocaleProvider),
      allowedCodes: scope.allowedCodes,
      defaultCode: scope.defaultCode,
    );
    final languages = bundledLanguagesFor(scope.allowedCodes);

    return WsSurface(
      key: const Key('settings-language-card'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 14),
            child: WsSectionHeader(
              title: t(WorkshopAdminKeys.settingsLanguage),
            ),
          ),
          const Divider(height: 1, color: WsPalette.border),
          for (var i = 0; i < languages.length; i++)
            WsRowTile(
              key: Key('settings-language-${languages[i].code}'),
              showDivider: i > 0,
              onTap: () => ref
                  .read(workshopBundledLocaleProvider.notifier)
                  .setLanguage(languages[i].code),
              title: Text(languages[i].nativeName),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WsPill(
                    label: wsLtr(languages[i].code.toUpperCase()),
                    tone: languages[i].code == activeLanguage
                        ? WsTone.success
                        : WsTone.neutral,
                    showDot: false,
                  ),
                  if (languages[i].code == activeLanguage) ...[
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: WsPalette.accent,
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

class _SettingsPasswordCard extends ConsumerStatefulWidget {
  const _SettingsPasswordCard();

  @override
  ConsumerState<_SettingsPasswordCard> createState() =>
      _SettingsPasswordCardState();
}

class _SettingsPasswordCardState extends ConsumerState<_SettingsPasswordCard> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  bool _busy = false;
  bool _obscure = true;
  bool _submitted = false;
  bool _saved = false;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    _current.addListener(_onChanged);
    _next.addListener(_onChanged);
    _confirm.addListener(_onChanged);
  }

  void _onChanged() => setState(() {
    _saved = false;
    _errorCode = null;
  });

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit(UiStrings t) async {
    if (_busy) return;
    setState(() => _submitted = true);
    final currentEmpty = _current.text.isEmpty;
    final nextErr = staffPasswordError(t, _next.text);
    final confirmErr = staffConfirmError(t, _next.text, _confirm.text);
    if (currentEmpty || nextErr != null || confirmErr != null) {
      return;
    }

    setState(() {
      _busy = true;
      _errorCode = null;
      _saved = false;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      if (!mounted) return;
      _current.clear();
      _next.clear();
      _confirm.clear();
      setState(() {
        _submitted = false;
        _saved = true;
      });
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

  String? _serverErrorText(UiStrings t) => switch (_errorCode) {
    'PASSWORD_CURRENT_INVALID' => t(WorkshopAdminKeys.passwordCurrentInvalid),
    'PASSWORD_UNCHANGED' => t(WorkshopAdminKeys.passwordUnchanged),
    'PASSWORD_POLICY_VIOLATION' => t(WorkshopAdminKeys.passwordPolicy),
    'GENERIC' => t(WorkshopAdminKeys.actionFailed),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    final currentErr = _submitted && _current.text.isEmpty
        ? t(WorkshopAdminKeys.requiredField)
        : null;
    final nextErr = _submitted || _next.text.isNotEmpty
        ? staffPasswordError(t, _next.text)
        : null;
    final confirmErr = _submitted || _confirm.text.isNotEmpty
        ? staffConfirmError(t, _next.text, _confirm.text)
        : null;
    final serverErr = _serverErrorText(t);

    return WsSurface(
      key: const Key('settings-password'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WsSectionHeader(title: t(WorkshopAdminKeys.changePassword)),
          const SizedBox(height: 6),
          Text(
            t(WorkshopAdminKeys.changePasswordSubtitle),
            style: type.body.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 16),
          WsField(
            key: const Key('change-password-current'),
            controller: _current,
            label: t(WorkshopAdminKeys.currentPassword),
            hintText: t(WorkshopAdminKeys.currentPassword),
            obscureText: _obscure,
            errorText: currentErr,
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
              ),
              tooltip: _obscure
                  ? t(WorkshopAdminKeys.showPassword)
                  : t(WorkshopAdminKeys.hidePassword),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          const SizedBox(height: 12),
          WsField(
            key: const Key('change-password-new'),
            controller: _next,
            label: t(WorkshopAdminKeys.newPassword),
            hintText: t(WorkshopAdminKeys.newPassword),
            obscureText: _obscure,
            errorText: nextErr,
          ),
          const SizedBox(height: 8),
          StaffPasswordStrengthMeter(password: _next.text),
          const SizedBox(height: 12),
          WsField(
            key: const Key('change-password-confirm'),
            controller: _confirm,
            label: t(WorkshopAdminKeys.confirmPasswordLabel),
            hintText: t(WorkshopAdminKeys.confirmPasswordHint),
            obscureText: true,
            errorText: confirmErr,
          ),
          if (serverErr != null) ...[
            const SizedBox(height: 12),
            WsBanner(
              key: const Key('settings-password-error'),
              message: serverErr,
              tone: WsTone.danger,
            ),
          ],
          if (_saved) ...[
            const SizedBox(height: 12),
            WsBanner(
              key: const Key('settings-password-success'),
              message: t(WorkshopAdminKeys.passwordUpdated),
              tone: WsTone.success,
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: WsButton(
              key: const Key('settings-password-save'),
              label: t(WorkshopAdminKeys.save),
              loading: _busy,
              onPressed: _busy ? null : () => _submit(t),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSessionCard extends StatelessWidget {
  const _SettingsSessionCard({required this.onSignOut});

  final Future<void> Function() onSignOut;

  Future<void> _confirmSignOut(BuildContext context, UiStrings t) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => WsSheet(
        title: t(WorkshopAdminKeys.signOut),
        body: Text(
          t(WorkshopAdminKeys.settingsSignOutConfirm),
          style: context.wsType.body.copyWith(color: WsPalette.ink),
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(WorkshopAdminKeys.cancel),
                variant: WsButtonVariant.tonal,
                onPressed: () => Navigator.of(sheetCtx).pop(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: const Key('settings-sign-out-confirm'),
                label: t(WorkshopAdminKeys.signOut),
                variant: WsButtonVariant.danger,
                onPressed: () => Navigator.of(sheetCtx).pop(true),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await onSignOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    return WsSurface(
      key: const Key('settings-session-card'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 420;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              WsSectionHeader(title: t(WorkshopAdminKeys.settingsSession)),
              const SizedBox(height: 6),
              Text(
                t(WorkshopAdminKeys.settingsSignOutBody),
                style: type.body.copyWith(color: WsPalette.muted),
              ),
            ],
          );
          final button = WsButton(
            key: const Key('settings-sign-out'),
            label: t(WorkshopAdminKeys.signOut),
            icon: Icons.logout,
            variant: WsButtonVariant.dangerTonal,
            expand: narrow,
            onPressed: () => _confirmSignOut(context, t),
          );

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [copy, const SizedBox(height: 16), button],
            );
          }
          return Row(
            children: [
              Expanded(child: copy),
              const SizedBox(width: 16),
              button,
            ],
          );
        },
      ),
    );
  }
}

/// Role label for the Organisation section header when the session payload
/// carries no organisation name (never the case for a real org role).
String _orgScopeFallback(UiStrings t, Role? role) => role == null
    ? t(WorkshopAdminKeys.workshopAdminTitle)
    : workshopRoleLabel(t, role);

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return '';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}

/// FIX.4/IMP-47: delivery channels + allowlist counts + last outcome.
/// Hidden while loading, on error, and when nothing is configured.
class _SettingsDeliveryCard extends ConsumerWidget {
  const _SettingsDeliveryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final readiness = ref.watch(deliveryReadinessProvider).asData?.value;
    if (readiness == null) return const SizedBox.shrink();
    final anyEnabled =
        readiness.emailEnabled ||
        readiness.smsEnabled ||
        readiness.whatsappEnabled;
    if (!anyEnabled &&
        !readiness.allowlistEnforced &&
        readiness.lastOutcome == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16),
      child: WsSurface(
        key: const Key('settings-delivery-card'),
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 14),
              child: WsSectionHeader(title: t(WorkshopAdminKeys.delivery)),
            ),
            const Divider(height: 1, color: WsPalette.border),
            _DeliveryChannelRow(
              label: t(WorkshopAdminKeys.channelEmail),
              enabled: readiness.emailEnabled,
              restrictedCount: readiness.allowlistEnforced
                  ? readiness.emailRecipientCount
                  : null,
            ),
            _DeliveryChannelRow(
              label: t(WorkshopAdminKeys.channelSms),
              enabled: readiness.smsEnabled,
              restrictedCount: readiness.allowlistEnforced
                  ? readiness.phoneRecipientCount
                  : null,
            ),
            _DeliveryChannelRow(
              label: t(WorkshopAdminKeys.channelWhatsapp),
              enabled: readiness.whatsappEnabled,
              restrictedCount: readiness.allowlistEnforced
                  ? readiness.phoneRecipientCount
                  : null,
            ),
            if (readiness.lastOutcome != null) ...[
              const Divider(height: 1, color: WsPalette.border),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 16),
                child: Text(
                  t(WorkshopAdminKeys.deliveryLastOutcome, <String, Object?>{
                    'status': _deliveryStatusLabel(
                      t,
                      readiness.lastOutcome!.status,
                    ),
                    'channel': _deliveryChannelLabel(
                      t,
                      readiness.lastOutcome!.channel,
                    ),
                    'time': wsRelativeTime(
                      DateTime.tryParse(readiness.lastOutcome!.createdAt ?? ''),
                      minutes: t(WorkshopAdminKeys.dashAgoMinutes),
                      hours: t(WorkshopAdminKeys.dashAgoHours),
                      days: t(WorkshopAdminKeys.dashAgoDays),
                    ),
                  }),
                  key: const Key('settings-delivery-last-outcome'),
                  style: type.meta.copyWith(color: WsPalette.muted),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DeliveryChannelRow extends StatelessWidget {
  const _DeliveryChannelRow({
    required this.label,
    required this.enabled,
    required this.restrictedCount,
  });

  final String label;
  final bool enabled;
  final int? restrictedCount;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: type.body.copyWith(color: WsPalette.ink)),
                if (restrictedCount != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    t(WorkshopAdminKeys.deliveryRestricted, <String, Object?>{
                      'count': '$restrictedCount',
                    }),
                    style: type.meta.copyWith(color: WsPalette.muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          WsPill(
            label: t(
              enabled
                  ? WorkshopAdminKeys.deliveryEnabled
                  : WorkshopAdminKeys.deliveryDisabled,
            ),
            tone: enabled ? WsTone.success : WsTone.neutral,
            showDot: false,
          ),
        ],
      ),
    );
  }
}

String _deliveryStatusLabel(UiStrings t, String code) {
  return switch (code.trim().toUpperCase()) {
    'QUEUED' => t(WorkshopAdminKeys.deliveryStatusQueued),
    'SENT' => t(WorkshopAdminKeys.deliveryStatusSent),
    'DELIVERED' => t(WorkshopAdminKeys.deliveryStatusDelivered),
    'FAILED' => t(WorkshopAdminKeys.deliveryStatusFailed),
    'RETRY_PENDING' => t(WorkshopAdminKeys.deliveryStatusRetryPending),
    'DEAD_LETTER' => t(WorkshopAdminKeys.deliveryStatusDeadLetter),
    _ => code,
  };
}

String _deliveryChannelLabel(UiStrings t, String code) {
  return switch (code.trim().toUpperCase()) {
    'EMAIL' => t(WorkshopAdminKeys.channelEmail),
    'SMS' => t(WorkshopAdminKeys.channelSms),
    'WHATSAPP' => t(WorkshopAdminKeys.channelWhatsapp),
    _ => code,
  };
}
