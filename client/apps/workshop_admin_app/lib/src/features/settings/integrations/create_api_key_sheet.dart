import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Opens the create-key sheet; resolves with the created key (secret included)
/// or null when dismissed. The caller shows the secret-once sheet.
Future<CreatedOrgApiKey?> showCreateApiKeySheet(BuildContext context) {
  return showModalBottomSheet<CreatedOrgApiKey>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _CreateApiKeySheet(),
  );
}

class _CreateApiKeySheet extends ConsumerStatefulWidget {
  const _CreateApiKeySheet();

  @override
  ConsumerState<_CreateApiKeySheet> createState() => _CreateApiKeySheetState();
}

class _CreateApiKeySheetState extends ConsumerState<_CreateApiKeySheet> {
  final TextEditingController _name = TextEditingController();
  final Set<String> _scopes = <String>{};
  String? _workshopId;
  DateTime? _expiresAt;
  bool _submitted = false;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    // Default the branch picker to the active branch; it only appears for
    // write scopes, so a read-only key is never silently branch-bound. Only a
    // branch the session actually serves is preselected (the dropdown asserts
    // its value is one of its items).
    final session = ref.read(authControllerProvider).value;
    final branches = branchesForOrganisation(
      session,
      session?.activeOrganisationId,
    );
    final activeId = session?.workshopId;
    _workshopId = branches.any((branch) => branch.workshopId == activeId)
        ? activeId
        : (branches.isEmpty ? null : branches.first.workshopId);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Write scopes need a branch (server Q89: org-wide keys are read-only).
  bool get _needsBranch => _scopes.any(apiKeyWriteScopes.contains);

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _expiresAt ?? now.add(const Duration(days: 90)),
      firstDate: now.add(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    // End of the picked local day: the key stays valid through it, and the
    // API sends the UTC instant, never a bare wall clock.
    setState(() {
      _expiresAt = DateTime(date.year, date.month, date.day, 23, 59, 59);
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _submitted = true;
      _failed = false;
    });
    if (_name.text.trim().isEmpty ||
        _scopes.isEmpty ||
        (_needsBranch && _workshopId == null)) {
      return;
    }
    setState(() => _busy = true);
    try {
      final created = await ref
          .read(adminApiProvider)
          .createApiKey(
            name: _name.text.trim(),
            scopes: <String>[
              for (final scope in apiKeyScopeCatalogue)
                if (_scopes.contains(scope)) scope,
            ],
            workshopId: _needsBranch ? _workshopId : null,
            expiresAt: _expiresAt,
          );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on Object {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final session = ref.watch(authControllerProvider).value;
    final branches = branchesForOrganisation(
      session,
      session?.activeOrganisationId,
    );

    final nameError = _submitted && _name.text.trim().isEmpty
        ? t(CommonKeys.validationRequiredField)
        : null;
    final branchError = _submitted && _needsBranch && _workshopId == null
        ? t(CommonKeys.validationRequiredField)
        : null;

    return WsSheet(
      title: t(WorkshopAdminKeys.create),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WsField(
            key: const Key('create-api-key-name'),
            controller: _name,
            label: t(CommonKeys.fieldDisplayName),
            hintText: t(CommonKeys.fieldDisplayName),
            errorText: nameError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          Text(
            t(WorkshopAdminKeys.staffAccess),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 6),
          for (final scope in apiKeyScopeCatalogue)
            WsRowTile(
              key: Key('create-api-key-scope-$scope'),
              selected: _scopes.contains(scope),
              showDivider: true,
              title: WsLtrText(scope),
              trailing: Icon(
                _scopes.contains(scope)
                    ? Icons.check_circle
                    : Icons.circle_outlined,
                size: 20,
                color: _scopes.contains(scope)
                    ? WsPalette.accent
                    : WsPalette.muted,
              ),
              onTap: () => setState(() {
                _failed = false;
                if (!_scopes.remove(scope)) _scopes.add(scope);
              }),
            ),
          if (_needsBranch) ...[
            const SizedBox(height: 18),
            Text(
              t(WorkshopAdminKeys.wsBranch),
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              key: const Key('create-api-key-branch'),
              initialValue: _workshopId,
              isExpanded: true,
              decoration: InputDecoration(
                errorText: branchError,
                filled: true,
                fillColor: WsPalette.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(WsShape.field),
                ),
              ),
              items: <DropdownMenuItem<String>>[
                for (final branch in branches)
                  DropdownMenuItem<String>(
                    value: branch.workshopId,
                    child: Text(branch.workshopName),
                  ),
              ],
              onChanged: (value) => setState(() => _workshopId = value),
            ),
          ],
          const SizedBox(height: 18),
          WsRowTile(
            key: const Key('create-api-key-expiry'),
            leadingIcon: Icons.event_outlined,
            title: Text(
              _expiresAt == null
                  ? t(WorkshopAdminKeys.jobsPickDateTime)
                  : wsYmmmDate(context, _expiresAt),
            ),
            trailing: _expiresAt == null
                ? const Icon(Icons.chevron_right, color: WsPalette.muted)
                : WsIconButton(
                    key: const Key('create-api-key-expiry-clear'),
                    icon: Icons.close,
                    semanticLabel: t(CommonKeys.buttonDelete),
                    onPressed: () => setState(() => _expiresAt = null),
                  ),
            onTap: _pickExpiry,
          ),
          if (_failed) ...[
            const SizedBox(height: 12),
            WsBanner(
              key: const Key('create-api-key-error'),
              message: t(WorkshopAdminKeys.actionFailed),
              tone: WsTone.danger,
            ),
          ],
        ],
      ),
      actions: Row(
        children: [
          Expanded(
            child: WsButton(
              label: t(CommonKeys.buttonCancel),
              variant: WsButtonVariant.tonal,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: WsButton(
              key: const Key('create-api-key-submit'),
              label: t(WorkshopAdminKeys.create),
              loading: _busy,
              onPressed: _submit,
            ),
          ),
        ],
      ),
    );
  }
}
