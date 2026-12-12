import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/staff/staff_form_rules.dart';
import 'package:workshop_admin_app/src/features/staff/staff_helpers.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Workshop Admin Create Staff ("The Bench") — renders inside
/// [WorkshopAdminShell] at `/workshop/staff/new`.
class StaffCreateFormPage extends ConsumerStatefulWidget {
  const StaffCreateFormPage({super.key});

  @override
  ConsumerState<StaffCreateFormPage> createState() =>
      _StaffCreateFormPageState();
}

class _StaffCreateFormPageState extends ConsumerState<StaffCreateFormPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();

  bool _obscure = true;
  bool _busy = false;
  bool _submitted = false;
  String? _emailServerError;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _name.addListener(_onChanged);
    _email.addListener(_onChanged);
    _password.addListener(_onChanged);
    _confirm.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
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

  Future<void> _submit() async {
    if (_busy) return;
    final t = UiStrings.of(context);
    setState(() {
      _submitted = true;
      _emailServerError = null;
      _formError = null;
    });

    final nameErr = staffNameError(t, _name.text);
    final emailErr = staffEmailError(t, _email.text);
    final passErr = staffPasswordError(t, _password.text);
    final confErr = staffConfirmError(t, _password.text, _confirm.text);

    if (nameErr != null) {
      _nameFocus.requestFocus();
      return;
    }
    if (emailErr != null) {
      _emailFocus.requestFocus();
      return;
    }
    if (passErr != null || confErr != null) {
      return;
    }

    setState(() => _busy = true);
    try {
      final created = await ref.read(adminApiProvider).createTechnician(
            email: _email.text.trim(),
            displayName: _name.text.trim(),
            initialPassword: _password.text,
          );
      if (!mounted) return;
      ref.invalidate(staffProvider);
      _toast(t(WorkshopAdminKeys.accountCreated));
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        if (created.userId.isNotEmpty) {
          router.go('/workshop/staff/${created.userId}');
        } else {
          router.go('/workshop/staff');
        }
      } else {
        Navigator.of(context).pop(created);
      }
    } on AppFailure catch (failure) {
      if (!mounted) return;
      if (failure.code == 'EMAIL_EXISTS') {
        setState(
          () => _emailServerError = t(WorkshopAdminKeys.emailAlreadyInUse),
        );
        _emailFocus.requestFocus();
      } else {
        setState(() => _formError = t(WorkshopAdminKeys.actionFailed));
      }
    } on Object {
      if (!mounted) return;
      setState(() => _formError = t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final roleLabel = staffRoleLabel(ref, t, 'TECHNICIAN');

    final nameErr = _submitted ? staffNameError(t, _name.text) : null;
    final emailErr =
        _emailServerError ?? (_submitted ? staffEmailError(t, _email.text) : null);
    final passErr = _submitted ? staffPasswordError(t, _password.text) : null;
    final confErr =
        _submitted ? staffConfirmError(t, _password.text, _confirm.text) : null;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.gutter.add(
            const EdgeInsetsDirectional.symmetric(vertical: 24),
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    WsIconButton(
                      key: const Key('staff-create-back'),
                      icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
                      semanticLabel: t(WorkshopAdminKeys.commonBack),
                      onPressed: _back,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        t(WorkshopAdminKeys.staffAdd),
                        style: type.page.copyWith(color: WsPalette.ink),
                      ),
                    ),
                    const SizedBox(width: 12),
                    WsButton(
                      key: const Key('staff-create-submit'),
                      label: t(WorkshopAdminKeys.create),
                      variant: WsButtonVariant.primary,
                      loading: _busy,
                      onPressed: _busy ? null : _submit,
                    ),
                  ],
                ),
                if (_formError != null) ...[
                  const SizedBox(height: 16),
                  WsBanner(
                    key: const Key('staff-create-error'),
                    message: _formError!,
                    tone: WsTone.danger,
                  ),
                ],
                const SizedBox(height: 20),
                WsSurface(
                  header: WsSectionHeader(
                    title: t(WorkshopAdminKeys.details),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      WsField(
                        key: const Key('staff-create-name'),
                        label: t(WorkshopAdminKeys.fullNameLabel),
                        hintText: t(WorkshopAdminKeys.fullNameHint),
                        controller: _name,
                        focusNode: _nameFocus,
                        errorText: nameErr,
                      ),
                      const SizedBox(height: 14),
                      WsField(
                        key: const Key('staff-create-email'),
                        label: t(WorkshopAdminKeys.emailLabel),
                        hintText: t(WorkshopAdminKeys.technicianEmailHint),
                        controller: _email,
                        focusNode: _emailFocus,
                        errorText: emailErr,
                        onChanged: (_) {
                          if (_emailServerError != null) {
                            setState(() => _emailServerError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Text(
                            t(WorkshopAdminKeys.role),
                            style: type.meta.copyWith(color: WsPalette.muted),
                          ),
                          const SizedBox(width: 12),
                          WsPill(label: roleLabel, tone: WsTone.neutral),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                WsSurface(
                  header: WsSectionHeader(
                    title: t(WorkshopAdminKeys.staffCredentials),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      WsField(
                        key: const Key('staff-create-password'),
                        label: t(WorkshopAdminKeys.temporaryPassword),
                        controller: _password,
                        obscureText: _obscure,
                        errorText: passErr,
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
                      const SizedBox(height: 14),
                      WsField(
                        key: const Key('staff-create-confirm'),
                        label: t(WorkshopAdminKeys.confirmPasswordLabel),
                        controller: _confirm,
                        obscureText: true,
                        errorText: confErr,
                      ),
                      const SizedBox(height: 14),
                      StaffPasswordStrengthMeter(password: _password.text),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
