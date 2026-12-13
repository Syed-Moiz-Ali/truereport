import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../workshops/atlas/password_policy.dart';
import '../workshops/atlas/staff_error_messages.dart';
import '../workshops/workshop_record_sheets.dart';

void _toast(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: error ? PtPalette.danger : PtPalette.accent,
      content: Text(message, style: const TextStyle(color: PtPalette.onAccent)),
    ),
  );
}

/// Platform admins at `/profile/admins` (FIX.2/D-FF-02): the people who can
/// approve platform changes under maker-checker. Listing, invite and disable
/// all go through `/api/v1/platform/admins`; the server owns the
/// LAST_PLATFORM_ADMIN guard.
class PlatformAdminsPage extends ConsumerWidget {
  const PlatformAdminsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final adminsAsync = ref.watch(platformAdminsProvider);
    final type = context.ptType;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPad = width < PtBreakpoints.phone ? 16.0 : 24.0;

    Future<void> invite() async {
      final created = await showPtModal<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _InvitePlatformAdminSheet(strings: strings),
      );
      if (created != true || !context.mounted) return;
      ref.invalidate(platformAdminsProvider);
      _toast(context, strings(PlatformAdminKeys.platformAdminsInvitedToast));
    }

    Future<void> disable(PlatformAccount admin) async {
      final reason = await showWorkshopReasonSheet(
        context: context,
        strings: strings,
        title: strings(PlatformAdminKeys.platformAdminsDisableTitle),
        confirmLabel: strings(CommonKeys.buttonDisable),
        destructive: true,
        body: strings(
          PlatformAdminKeys.platformAdminsDisableBody,
          <String, Object?>{'name': admin.displayName},
        ),
      );
      if (reason == null || !context.mounted) return;
      try {
        await ref
            .read(platformApiProvider)
            .disablePlatformAdmin(admin.userId, reason);
      } on Object catch (error) {
        if (!context.mounted) return;
        _toast(context, staffErrorMessage(strings, error), error: true);
        return;
      }
      ref.invalidate(platformAdminsProvider);
      if (context.mounted) {
        _toast(context, strings(PlatformAdminKeys.platformAdminsDisabledToast));
      }
    }

    return PtShell(
      currentRoute: '/profile/admins',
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
                Text(
                  strings(PlatformAdminKeys.platformAdminsTitle),
                  style: type.page,
                ),
                const SizedBox(height: 4),
                Text(
                  strings(PlatformAdminKeys.platformAdminsSubtitle),
                  style: type.meta,
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: PtButton(
                    key: const Key('platform-admins-invite'),
                    label: strings(PlatformAdminKeys.platformAdminsInvite),
                    icon: Icons.person_add_alt_rounded,
                    onPressed: invite,
                  ),
                ),
                const SizedBox(height: 20),
                adminsAsync.when(
                  loading: () => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(height: 12),
                        const PtSurface(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              PtSkeleton(height: 20),
                              SizedBox(height: 8),
                              PtSkeleton(height: 16, width: 220),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  error: (_, _) => PtError(
                    message: strings(CommonKeys.stateError),
                    retryLabel: strings(CommonKeys.buttonRetry),
                    onRetry: () => ref.invalidate(platformAdminsProvider),
                  ),
                  data: (admins) {
                    if (admins.isEmpty) {
                      return PtEmpty(
                        title: strings(
                          PlatformAdminKeys.platformAdminsEmptyTitle,
                        ),
                        message: strings(
                          PlatformAdminKeys.platformAdminsEmptyBody,
                        ),
                        icon: Icons.admin_panel_settings_outlined,
                        action: PtButton(
                          label: strings(
                            PlatformAdminKeys.platformAdminsInvite,
                          ),
                          icon: Icons.person_add_alt_rounded,
                          onPressed: invite,
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < admins.length; i++) ...[
                          if (i > 0) const SizedBox(height: 12),
                          _AdminRow(
                            admin: admins[i],
                            strings: strings,
                            onDisable: () => disable(admins[i]),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminRow extends StatelessWidget {
  const _AdminRow({
    required this.admin,
    required this.strings,
    required this.onDisable,
  });

  final PlatformAccount admin;
  final UiStrings strings;
  final VoidCallback onDisable;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final active = admin.status == 'ACTIVE';
    final initials = _initials(admin.displayName);
    final email = admin.email.isNotEmpty ? admin.email : admin.emailMasked;
    return PtSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: PtPalette.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: initials.isEmpty
                    ? const Icon(
                        Icons.person_rounded,
                        size: 22,
                        color: PtPalette.accent,
                      )
                    : Text(
                        initials,
                        style: type.body.copyWith(
                          color: PtPalette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      admin.displayName,
                      style: type.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        email,
                        style: type.meta,
                        textAlign: TextAlign.start,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              PtPill(
                label: strings(
                  active ? CommonKeys.statusActive : CommonKeys.statusDisabled,
                ),
                tone: active ? PtTone.success : PtTone.danger,
              ),
            ],
          ),
          if (active) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: PtButton(
                key: ValueKey('platform-admin-disable-${admin.userId}'),
                label: strings(CommonKeys.buttonDisable),
                variant: PtButtonVariant.danger,
                onPressed: onDisable,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }
}

class _InvitePlatformAdminSheet extends ConsumerStatefulWidget {
  const _InvitePlatformAdminSheet({required this.strings});

  final UiStrings strings;

  @override
  ConsumerState<_InvitePlatformAdminSheet> createState() =>
      _InvitePlatformAdminSheetState();
}

class _InvitePlatformAdminSheetState
    extends ConsumerState<_InvitePlatformAdminSheet> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _obscure = true;
  bool _busy = false;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _serverError;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = widget.strings;
    final name = _name.text.trim();
    final email = _email.text.trim();
    final nameErr = name.isEmpty ? s(CommonKeys.validationRequiredField) : null;
    final emailErr = email.isEmpty
        ? s(CommonKeys.validationRequiredField)
        : !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
        ? s(CommonKeys.validationInvalidEmail)
        : null;
    final passErr = accountPasswordError(s, _password.text);
    final confirmErr = accountPasswordConfirmError(
      s,
      _password.text,
      _confirm.text,
    );
    setState(() {
      _nameError = nameErr;
      _emailError = emailErr;
      _passwordError = passErr;
      _confirmError = confirmErr;
      _serverError = null;
    });
    if (nameErr != null) {
      _nameFocus.requestFocus();
      return;
    }
    if (emailErr != null) {
      _emailFocus.requestFocus();
      return;
    }
    if (passErr != null) {
      _passwordFocus.requestFocus();
      return;
    }
    if (confirmErr != null) {
      _confirmFocus.requestFocus();
      return;
    }
    if (_busy) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(platformApiProvider)
          .createPlatformAdmin(
            email: email,
            displayName: name,
            temporaryPassword: _password.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _serverError = staffErrorMessage(s, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final type = context.ptType;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        child: PtSheet(
          key: const Key('platform-admin-invite-sheet'),
          title: s(PlatformAdminKeys.platformAdminsInviteTitle),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s(PlatformAdminKeys.platformAdminsHelper), style: type.meta),
              const SizedBox(height: 12),
              if (_serverError != null) ...[
                PtBanner(
                  key: const Key('platform-admin-invite-error'),
                  tone: PtTone.danger,
                  message: _serverError!,
                ),
                const SizedBox(height: 12),
              ],
              PtField(
                key: const Key('platform-admin-invite-name'),
                label: '${s(CommonKeys.fieldDisplayName)} *',
                controller: _name,
                focusNode: _nameFocus,
                errorText: _nameError,
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
              ),
              const SizedBox(height: 12),
              PtField(
                key: const Key('platform-admin-invite-email'),
                label: '${s(CommonKeys.fieldEmail)} *',
                controller: _email,
                focusNode: _emailFocus,
                errorText: _emailError,
                onChanged: (_) {
                  if (_emailError != null) setState(() => _emailError = null);
                },
              ),
              const SizedBox(height: 12),
              PtField(
                key: const Key('platform-admin-invite-password'),
                label: '${s(CommonKeys.fieldTemporaryPassword)} *',
                helperText: s(PlatformAdminKeys.platformAdminsHelper),
                controller: _password,
                focusNode: _passwordFocus,
                errorText: _passwordError,
                obscureText: _obscure,
                suffixIcon: PtIconButton(
                  icon: _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  semanticLabel: s(CommonKeys.buttonShowPassword),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                onChanged: (_) {
                  if (_passwordError != null) {
                    setState(() => _passwordError = null);
                  }
                },
              ),
              const SizedBox(height: 12),
              PtField(
                key: const Key('platform-admin-invite-confirm'),
                label: '${s(CommonKeys.fieldConfirmPassword)} *',
                controller: _confirm,
                focusNode: _confirmFocus,
                errorText: _confirmError,
                obscureText: true,
                onChanged: (_) {
                  if (_confirmError != null) {
                    setState(() => _confirmError = null);
                  }
                },
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  PtButton(
                    key: const Key('platform-admin-invite-cancel'),
                    label: s(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  PtButton(
                    key: const Key('platform-admin-invite-submit'),
                    label: s(PlatformAdminKeys.platformAdminsInvite),
                    busy: _busy,
                    onPressed: _busy ? null : _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
