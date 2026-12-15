import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth_controller.dart';
import 'signin_copy.dart';

/// M0-08: shared forgot-password dialog for all three sign-in pages.
///
/// Neutral by construction: any well-formed email ends on the same
/// confirmation state (the server answers 202 whether or not an
/// account exists). A 429 (`RATE_LIMITED`) surfaces the localized
/// too-many-attempts copy; other failures show the generic message.
Future<void> showForgotPasswordDialog(
  BuildContext context,
  WidgetRef ref, {
  required ForgotPasswordCopy copy,
  String initialEmail = '',
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _ForgotPasswordDialog(
      copy: copy,
      initialEmail: initialEmail,
      onSubmit: (email) =>
          ref.read(authControllerProvider.notifier).forgotPassword(email),
    ),
  );
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({
    required this.copy,
    required this.initialEmail,
    required this.onSubmit,
  });

  final ForgotPasswordCopy copy;
  final String initialEmail;
  final Future<void> Function(String email) onSubmit;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  bool _busy = false;
  bool _sent = false;
  String? _errorText;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    final text = value ?? '';
    if (text.trim().isEmpty) {
      return widget.copy.requiredError;
    }
    return Validators.email(text) == null
        ? null
        : widget.copy.invalidEmailError;
  }

  Future<void> _send() async {
    if (_busy) return;
    final valid = _validate(_email.text);
    if (valid != null) {
      setState(() => _errorText = valid);
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await widget.onSubmit(_email.text.trim());
      if (!mounted) return;
      setState(() => _sent = true);
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(
        () => _errorText =
            (failure.code == 'RATE_LIMITED' || failure.statusCode == 429)
            ? widget.copy.tooManyMessage
            : widget.copy.genericError,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorText = widget.copy.genericError);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final copy = widget.copy;

    if (_sent) {
      return AlertDialog(
        title: Text(copy.title, style: ws.cardTitle),
        content: Semantics(
          liveRegion: true,
          child: Text(
            copy.sentMessage,
            key: const Key('forgot-password-sent'),
            style: ws.body,
          ),
        ),
        actions: [
          TextButton(
            key: const Key('forgot-password-close'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(copy.closeLabel),
          ),
        ],
      );
    }

    return AlertDialog(
      title: Text(copy.title, style: ws.cardTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(copy.body, style: ws.body.copyWith(color: ws.muted)),
          const SizedBox(height: 16),
          WorkshopTextField(
            key: const Key('forgot-password-email'),
            controller: _email,
            label: copy.emailLabel,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofocus: true,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            validator: _validate,
            onFieldSubmitted: (_) {
              if (!_busy) _send();
            },
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                _errorText!,
                key: const Key('forgot-password-error'),
                style: ws.body.copyWith(color: ws.danger),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const Key('forgot-password-cancel'),
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(copy.cancelLabel),
        ),
        TextButton(
          key: const Key('forgot-password-send'),
          onPressed: _busy ? null : _send,
          child: Text(copy.sendLabel),
        ),
      ],
    );
  }
}
