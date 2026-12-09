import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'atlas/password_policy.dart';
import 'atlas/staff_error_messages.dart';

/// Opens a Control Room bottom sheet asking for a required reason.
Future<String?> showWorkshopReasonSheet({
  required BuildContext context,
  required UiStrings strings,
  required String title,
  required String confirmLabel,
  bool destructive = false,
  String? body,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ReasonSheet(
      strings: strings,
      title: title,
      confirmLabel: confirmLabel,
      destructive: destructive,
      body: body,
    ),
  );
}

/// Opens a Control Room bottom sheet to create a `WORKSHOP_ADMIN` for [workshopId].
Future<bool?> showWorkshopAddAdminSheet({
  required BuildContext context,
  required UiStrings strings,
  required String workshopId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddAdminSheet(
      strings: strings,
      workshopId: workshopId,
    ),
  );
}

/// Opens a Control Room bottom sheet to reset [account]'s password.
Future<bool?> showWorkshopResetPasswordSheet({
  required BuildContext context,
  required UiStrings strings,
  required PlatformAccount account,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ResetPasswordSheet(
      strings: strings,
      account: account,
    ),
  );
}

class _ReasonSheet extends StatefulWidget {
  const _ReasonSheet({
    required this.strings,
    required this.title,
    required this.confirmLabel,
    required this.destructive,
    this.body,
  });

  final UiStrings strings;
  final String title;
  final String confirmLabel;
  final bool destructive;
  final String? body;

  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = widget.strings(CommonKeys.validationRequiredField));
      _focus.requestFocus();
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: PtSheet(
        key: const Key('workshop-reason-sheet'),
        title: widget.title,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.body != null && widget.body!.isNotEmpty) ...[
              Text(widget.body!, style: type.body),
              const SizedBox(height: 12),
            ],
            PtField(
              key: const Key('sheet-reason-field'),
              label: '${widget.strings(CommonKeys.fieldReason)} *',
              hintText: widget.strings(CommonKeys.fieldReason),
              controller: _controller,
              focusNode: _focus,
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  key: const Key('sheet-reason-cancel'),
                  label: widget.strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 10),
                PtButton(
                  key: const Key('sheet-reason-confirm'),
                  label: widget.confirmLabel,
                  variant: widget.destructive
                      ? PtButtonVariant.danger
                      : PtButtonVariant.primary,
                  onPressed: _submit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AddAdminSheet extends ConsumerStatefulWidget {
  const _AddAdminSheet({
    required this.strings,
    required this.workshopId,
  });

  final UiStrings strings;
  final String workshopId;

  @override
  ConsumerState<_AddAdminSheet> createState() => _AddAdminSheetState();
}

class _AddAdminSheetState extends ConsumerState<_AddAdminSheet> {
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
      await ref.read(platformApiProvider).createUser(
            email: email,
            displayName: name,
            temporaryPassword: _password.text,
            role: 'WORKSHOP_ADMIN',
            workshopId: widget.workshopId,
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
          key: const Key('workshop-add-admin-sheet'),
          title: s(PlatformAdminKeys.workshopAddAdministrator),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s(PlatformAdminKeys.addStaffRoleAdminDescription),
                style: type.meta,
              ),
              const SizedBox(height: 12),
              if (_serverError != null) ...[
                PtBanner(
                  key: const Key('add-admin-error'),
                  tone: PtTone.danger,
                  message: _serverError!,
                ),
                const SizedBox(height: 12),
              ],
              PtField(
                key: const Key('add-admin-name'),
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
                key: const Key('add-admin-email'),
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
                key: const Key('add-admin-password'),
                label: '${s(CommonKeys.fieldTemporaryPassword)} *',
                helperText: s(PlatformAdminKeys.addStaffHelperTemporaryPassword),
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
                key: const Key('add-admin-confirm'),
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
                    key: const Key('add-admin-cancel'),
                    label: s(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  PtButton(
                    key: const Key('add-admin-submit'),
                    label: s(PlatformAdminKeys.workshopAddAdministrator),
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

class _ResetPasswordSheet extends ConsumerStatefulWidget {
  const _ResetPasswordSheet({
    required this.strings,
    required this.account,
  });

  final UiStrings strings;
  final PlatformAccount account;

  @override
  ConsumerState<_ResetPasswordSheet> createState() =>
      _ResetPasswordSheetState();
}

class _ResetPasswordSheetState extends ConsumerState<_ResetPasswordSheet> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _obscure = true;
  bool _busy = false;
  String? _passwordError;
  String? _confirmError;
  String? _serverError;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = widget.strings;
    final passErr = accountPasswordError(s, _password.text);
    final confirmErr = accountPasswordConfirmError(
      s,
      _password.text,
      _confirm.text,
    );
    setState(() {
      _passwordError = passErr;
      _confirmError = confirmErr;
      _serverError = null;
    });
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
          .resetUserPassword(widget.account.userId, _password.text);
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
    final email = widget.account.emailMasked.isNotEmpty
        ? widget.account.emailMasked
        : widget.account.email;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        child: PtSheet(
          key: const Key('workshop-reset-password-sheet'),
          title: s(PlatformAdminKeys.workshopRecordResetPassword),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.account.displayName, style: type.cardTitle),
              const SizedBox(height: 2),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(email, style: type.meta),
              ),
              const SizedBox(height: 12),
              if (_serverError != null) ...[
                PtBanner(
                  key: const Key('reset-pass-error'),
                  tone: PtTone.danger,
                  message: _serverError!,
                ),
                const SizedBox(height: 12),
              ],
              PtField(
                key: const Key('reset-pass-new'),
                label: '${s(CommonKeys.fieldTemporaryPassword)} *',
                helperText: s(PlatformAdminKeys.addStaffHelperTemporaryPassword),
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
                key: const Key('reset-pass-confirm'),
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
                    key: const Key('reset-pass-cancel'),
                    label: s(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  PtButton(
                    key: const Key('reset-pass-submit'),
                    label: s(PlatformAdminKeys.workshopRecordResetPassword),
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
