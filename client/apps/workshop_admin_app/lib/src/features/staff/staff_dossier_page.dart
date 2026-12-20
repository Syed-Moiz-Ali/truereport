import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/staff/staff_creation_override_card.dart';
import 'package:workshop_admin_app/src/features/staff/staff_form_rules.dart';
import 'package:workshop_admin_app/src/features/staff/staff_helpers.dart';
import 'package:workshop_admin_app/src/features/staff/staff_transfer_sheet.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Workshop Admin Staff Dossier ("The Bench") — renders inside
/// [WorkshopAdminShell] at `/workshop/staff/:id`.
class StaffDossierPage extends ConsumerStatefulWidget {
  const StaffDossierPage({required this.memberId, super.key});

  final String memberId;

  @override
  ConsumerState<StaffDossierPage> createState() => _StaffDossierPageState();
}

class _StaffDossierPageState extends ConsumerState<StaffDossierPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _credentialsSuccess;
  String? _credentialsError;

  @override
  void initState() {
    super.initState();
    _password.addListener(_onChanged);
    _confirm.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _back() {
    final router = GoRouter.maybeOf(context);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (router != null) {
      router.go('/workshop/staff');
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: WsPalette.ink,
      ),
    );
  }

  Future<void> _submitReset(StaffMember member, String password) async {
    if (_busy) return;
    final t = UiStrings.of(context);
    setState(() {
      _busy = true;
      _credentialsSuccess = null;
      _credentialsError = null;
    });
    try {
      await ref
          .read(adminApiProvider)
          .resetTechnicianPassword(member.userId, password);
      if (!mounted) return;
      _password.clear();
      _confirm.clear();
      ref.invalidate(staffProvider);
      setState(() => _credentialsSuccess = t(WorkshopAdminKeys.contentSaved));
      _toast(t(WorkshopAdminKeys.contentSaved));
    } on Object {
      if (!mounted) return;
      setState(() => _credentialsError = t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openResetSheet(StaffMember member) async {
    final t = UiStrings.of(context);
    final newPassword = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ResetPasswordSheet(),
    );
    if (newPassword == null || !mounted) return;
    await _submitReset(member, newPassword);
    if (!mounted && _credentialsError != null) {
      _toast(t(WorkshopAdminKeys.actionFailed));
    }
  }

  Future<void> _openLifecycleSheet(
    StaffMember member, {
    required bool deactivate,
  }) async {
    final t = UiStrings.of(context);
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LifecycleReasonSheet(deactivate: deactivate),
    );
    if (reason == null || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(adminApiProvider)
          .setTechnicianEnabled(member.userId, !deactivate, reason);
      if (!mounted) return;
      ref.invalidate(staffProvider);
      _toast(t(WorkshopAdminKeys.contentSaved));
    } on Object {
      if (!mounted) return;
      _toast(t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  StaffMember? _findMember(List<StaffMember> members) {
    for (final m in members) {
      if (m.userId == widget.memberId) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final staffAsync = ref.watch(staffProvider);
    final session = ref.watch(authControllerProvider).value;
    final wide = MediaQuery.sizeOf(context).width >= WsBreakpoints.tablet;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.gutter.add(
            const EdgeInsetsDirectional.symmetric(vertical: 24),
          ),
          sliver: SliverToBoxAdapter(
            child: staffAsync.when(
              loading: () => Column(
                key: const Key('staff-member-loading'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DossierHeader(
                    title: t(WorkshopAdminKeys.staffTitle),
                    statusPill: null,
                    primaryLabel: null,
                    busy: false,
                    onBack: _back,
                    onPrimary: null,
                  ),
                  const SizedBox(height: 20),
                  const WsSkeleton(lines: 4),
                  const SizedBox(height: 16),
                  const WsSkeleton(lines: 4),
                ],
              ),
              error: (_, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DossierHeader(
                    title: t(WorkshopAdminKeys.staffTitle),
                    statusPill: null,
                    primaryLabel: null,
                    busy: false,
                    onBack: _back,
                    onPrimary: null,
                  ),
                  const SizedBox(height: 16),
                  WsError(
                    key: const Key('staff-member-error'),
                    message: t(WorkshopAdminKeys.commonLoadFailed),
                    retryLabel: t(WorkshopAdminKeys.retryAction),
                    onRetry: () => ref.invalidate(staffProvider),
                  ),
                ],
              ),
              data: (members) {
                final member = _findMember(members);
                if (member == null) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _DossierHeader(
                        title: t(WorkshopAdminKeys.staffTitle),
                        statusPill: null,
                        primaryLabel: null,
                        busy: false,
                        onBack: _back,
                        onPrimary: null,
                      ),
                      const SizedBox(height: 16),
                      WsEmpty(
                        key: const Key('staff-member-not-found'),
                        title: t(WorkshopAdminKeys.noTechnicians),
                        action: WsButton(
                          label: t(WorkshopAdminKeys.commonBack),
                          variant: WsButtonVariant.tonal,
                          onPressed: _back,
                        ),
                      ),
                    ],
                  );
                }

                final isSelf = session?.user.id == member.userId;
                final isDisabled = member.status == 'DISABLED';
                final badge = staffStatusBadge(ref, t, member.status);
                final roleLabel = staffRoleLabel(ref, t, member.role);

                final String? primaryLabel = isDisabled
                    ? t(WorkshopAdminKeys.reactivate)
                    : member.role == 'TECHNICIAN'
                    ? t(WorkshopAdminKeys.staffResetPassword)
                    : null;
                final VoidCallback? primaryAction =
                    _busy || primaryLabel == null
                    ? null
                    : isDisabled
                    ? () => _openLifecycleSheet(member, deactivate: false)
                    : () => _openResetSheet(member);

                final identityCard = WsSurface(
                  key: const Key('staff-identity-card'),
                  child: Row(
                    children: [
                      StaffAvatarTile(name: member.displayName, size: 56),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              member.displayName,
                              style: context.wsType.section.copyWith(
                                color: WsPalette.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            WsLtrText(
                              member.emailMasked,
                              style: context.wsType.meta.copyWith(
                                color: WsPalette.muted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                WsPill(label: roleLabel, tone: WsTone.neutral),
                                WsPill(label: badge.label, tone: badge.tone),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );

                final accessCard = WsSurface(
                  key: const Key('staff-access-card'),
                  header: WsSectionHeader(
                    title: t(WorkshopAdminKeys.staffAccess),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _FactRow(
                        label: t(WorkshopAdminKeys.role),
                        value: roleLabel,
                      ),
                      _FactRow(
                        label: t(WorkshopAdminKeys.status),
                        value: badge.label,
                      ),
                      if (member.userId.isNotEmpty)
                        _FactRow(label: 'ID', value: wsLtr(member.userId)),
                    ],
                  ),
                );

                final canTransfer =
                    member.role == 'TECHNICIAN' &&
                    !isSelf &&
                    member.status == 'ACTIVE';
                final transferCard = canTransfer
                    ? StaffTransferCard(member: member)
                    : null;

                final canSubmitInline =
                    !_busy &&
                    staffPasswordAcceptable(_password.text) &&
                    _confirm.text == _password.text;

                final credentialsCard = member.role != 'TECHNICIAN'
                    ? null
                    : WsSurface(
                        key: const Key('staff-credentials-card'),
                        header: WsSectionHeader(
                          title: t(WorkshopAdminKeys.staffCredentials),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_credentialsSuccess != null) ...[
                              WsBanner(
                                key: const Key('staff-credentials-success'),
                                message: _credentialsSuccess!,
                                tone: WsTone.success,
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_credentialsError != null) ...[
                              WsBanner(
                                key: const Key('staff-credentials-error'),
                                message: _credentialsError!,
                                tone: WsTone.danger,
                              ),
                              const SizedBox(height: 12),
                            ],
                            WsField(
                              key: const Key('staff-reset-password'),
                              label: t(WorkshopAdminKeys.temporaryPassword),
                              controller: _password,
                              obscureText: _obscure,
                              errorText: _password.text.isEmpty
                                  ? null
                                  : staffPasswordError(t, _password.text),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18,
                                ),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                            const SizedBox(height: 12),
                            WsField(
                              key: const Key('staff-confirm-password'),
                              label: t(WorkshopAdminKeys.confirmPasswordLabel),
                              controller: _confirm,
                              obscureText: true,
                              errorText: _confirm.text.isEmpty
                                  ? null
                                  : staffConfirmError(
                                      t,
                                      _password.text,
                                      _confirm.text,
                                    ),
                            ),
                            const SizedBox(height: 12),
                            StaffPasswordStrengthMeter(
                              password: _password.text,
                            ),
                            const SizedBox(height: 14),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: WsButton(
                                key: const Key('staff-reset-inline-save'),
                                label: t(WorkshopAdminKeys.save),
                                variant: WsButtonVariant.tonal,
                                loading: _busy,
                                onPressed: canSubmitInline
                                    ? () => _submitReset(member, _password.text)
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      );

                final lifecycleCard = WsSurface(
                  key: const Key('staff-lifecycle-card'),
                  header: WsSectionHeader(
                    title: t(WorkshopAdminKeys.staffLifecycle),
                  ),
                  child: isSelf
                      ? WsBanner(
                          key: const Key('staff-self-note'),
                          message: t(WorkshopAdminKeys.staffSelfNote),
                          tone: WsTone.info,
                        )
                      : isDisabled
                      ? WsButton(
                          key: const Key('staff-reactivate-button'),
                          label: t(WorkshopAdminKeys.reactivate),
                          variant: WsButtonVariant.tonal,
                          expand: true,
                          onPressed: _busy
                              ? null
                              : () => _openLifecycleSheet(
                                  member,
                                  deactivate: false,
                                ),
                        )
                      : WsButton(
                          key: const Key('staff-deactivate-button'),
                          label: t(WorkshopAdminKeys.deactivate),
                          variant: WsButtonVariant.dangerTonal,
                          expand: true,
                          onPressed: _busy
                              ? null
                              : () => _openLifecycleSheet(
                                  member,
                                  deactivate: true,
                                ),
                        ),
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _DossierHeader(
                      title: member.displayName,
                      statusPill: WsPill(label: badge.label, tone: badge.tone),
                      primaryLabel: primaryLabel,
                      busy: _busy,
                      onBack: _back,
                      onPrimary: primaryAction,
                    ),
                    const SizedBox(height: 20),
                    identityCard,
                    const SizedBox(height: 16),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 7,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                accessCard,
                                StaffCreationOverrideCard(member: member),
                                if (credentialsCard != null) ...[
                                  const SizedBox(height: 16),
                                  credentialsCard,
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                lifecycleCard,
                                if (transferCard != null) ...[
                                  const SizedBox(height: 16),
                                  transferCard,
                                ],
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      accessCard,
                      StaffCreationOverrideCard(member: member),
                      if (credentialsCard != null) ...[
                        const SizedBox(height: 16),
                        credentialsCard,
                      ],
                      const SizedBox(height: 16),
                      lifecycleCard,
                      if (transferCard != null) ...[
                        const SizedBox(height: 16),
                        transferCard,
                      ],
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _DossierHeader extends StatelessWidget {
  const _DossierHeader({
    required this.title,
    required this.statusPill,
    required this.primaryLabel,
    required this.busy,
    required this.onBack,
    required this.onPrimary,
  });

  final String title;
  final Widget? statusPill;
  final String? primaryLabel;
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback? onPrimary;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            WsIconButton(
              key: const Key('staff-back'),
              icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
              semanticLabel: t(WorkshopAdminKeys.commonBack),
              onPressed: onBack,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(title, style: type.page.copyWith(color: WsPalette.ink)),
                  ?statusPill,
                ],
              ),
            ),
          ],
        ),
        if (primaryLabel != null)
          WsButton(
            key: const Key('staff-dossier-primary'),
            label: primaryLabel!,
            variant: WsButtonVariant.primary,
            loading: busy,
            onPressed: onPrimary,
          ),
      ],
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: type.body.copyWith(
                color: WsPalette.ink,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResetPasswordSheet extends StatefulWidget {
  const _ResetPasswordSheet();

  @override
  State<_ResetPasswordSheet> createState() => _ResetPasswordSheetState();
}

class _ResetPasswordSheetState extends State<_ResetPasswordSheet> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(_changed);
    _confirm.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final t = UiStrings.of(context);
    final err =
        staffPasswordError(t, _password.text) ??
        staffConfirmError(t, _password.text, _confirm.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.of(context).pop(_password.text);
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return WsSheet(
      key: const Key('staff-reset-sheet'),
      title: t(WorkshopAdminKeys.staffResetPassword),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) ...[
            WsBanner(message: _error!, tone: WsTone.danger),
            const SizedBox(height: 12),
          ],
          WsField(
            key: const Key('staff-sheet-password'),
            label: t(WorkshopAdminKeys.temporaryPassword),
            controller: _password,
            obscureText: true,
          ),
          const SizedBox(height: 12),
          WsField(
            key: const Key('staff-sheet-confirm'),
            label: t(WorkshopAdminKeys.confirmPasswordLabel),
            controller: _confirm,
            obscureText: true,
          ),
          const SizedBox(height: 12),
          StaffPasswordStrengthMeter(password: _password.text),
        ],
      ),
      actions: Row(
        children: [
          Expanded(
            child: WsButton(
              label: t(WorkshopAdminKeys.cancel),
              variant: WsButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: WsButton(
              key: const Key('staff-sheet-reset-submit'),
              label: t(WorkshopAdminKeys.save),
              variant: WsButtonVariant.primary,
              onPressed: _submit,
            ),
          ),
        ],
      ),
    );
  }
}

class _LifecycleReasonSheet extends StatefulWidget {
  const _LifecycleReasonSheet({required this.deactivate});

  final bool deactivate;

  @override
  State<_LifecycleReasonSheet> createState() => _LifecycleReasonSheetState();
}

class _LifecycleReasonSheetState extends State<_LifecycleReasonSheet> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final t = UiStrings.of(context);
    final trimmed = _reason.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = t(WorkshopAdminKeys.commonReasonRequired));
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final title = widget.deactivate
        ? t(WorkshopAdminKeys.deactivate)
        : t(WorkshopAdminKeys.reactivate);

    return WsSheet(
      key: const Key('staff-lifecycle-sheet'),
      title: title,
      body: WsField(
        key: const Key('staff-lifecycle-reason'),
        label: t(WorkshopAdminKeys.jobsChangeReason),
        controller: _reason,
        errorText: _error,
      ),
      actions: Row(
        children: [
          Expanded(
            child: WsButton(
              label: t(WorkshopAdminKeys.cancel),
              variant: WsButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: WsButton(
              key: const Key('staff-lifecycle-confirm'),
              label: title,
              variant: widget.deactivate
                  ? WsButtonVariant.dangerTonal
                  : WsButtonVariant.primary,
              onPressed: _submit,
            ),
          ),
        ],
      ),
    );
  }
}
