import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import '../workshops/atlas/staff_error_messages.dart';

/// Opens a Control Room sheet to move [account] to another workshop
/// (P-G8, M2-04). The server's `/platform/users/{id}/transfer` route owns
/// the real rules (last workshop admin, duplicate membership, ...).
Future<bool?> showWorkshopTransferSheet({
  required BuildContext context,
  required UiStrings strings,
  required PlatformAccount account,
}) {
  return showPtModal<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TransferSheet(strings: strings, account: account),
  );
}

class _TransferSheet extends ConsumerStatefulWidget {
  const _TransferSheet({required this.strings, required this.account});

  final UiStrings strings;
  final PlatformAccount account;

  @override
  ConsumerState<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends ConsumerState<_TransferSheet> {
  final _reason = TextEditingController();
  final _reasonFocus = FocusNode();
  String? _targetId;
  String? _targetName;
  String? _targetError;
  String? _reasonError;
  String? _serverError;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    _reasonFocus.dispose();
    super.dispose();
  }

  List<HierarchyWorkshop> _targetWorkshops({bool watch = false}) {
    final async = watch
        ? ref.watch(hierarchyStateProvider)
        : ref.read(hierarchyStateProvider);
    return (async.asData?.value.workshops ?? const <HierarchyWorkshop>[])
        .where((w) => w.id != widget.account.workshopId)
        .toList(growable: false);
  }

  Future<void> _submit() async {
    final strings = widget.strings;
    final workshops = _targetWorkshops();
    final target = _targetId ?? (workshops.isEmpty ? null : workshops.first.id);
    final reason = _reason.text.trim();
    setState(() {
      _targetError = target == null
          ? strings(CommonKeys.validationRequiredField)
          : null;
      _reasonError = reason.isEmpty
          ? strings(CommonKeys.validationRequiredField)
          : null;
      _serverError = null;
    });
    if (target == null) return;
    if (reason.isEmpty) {
      _reasonFocus.requestFocus();
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(platformApiProvider)
          .transferUser(widget.account.userId, target, reason);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _serverError = staffErrorMessage(strings, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final type = context.ptType;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final workshops = _targetWorkshops(watch: true);
    final names = workshops.map((w) => w.name).toList(growable: false);
    final selectedName = _targetName ?? (names.isEmpty ? '' : names.first);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        child: PtSheet(
          key: const Key('workshop-transfer-sheet'),
          title: 'Transfer',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.account.displayName, style: type.cardTitle),
              const SizedBox(height: 12),
              if (_serverError != null) ...[
                PtBanner(
                  key: const Key('transfer-error'),
                  tone: PtTone.danger,
                  message: _serverError!,
                ),
                const SizedBox(height: 12),
              ],
              if (names.isEmpty)
                Text(
                  strings(PlatformAdminKeys.emptyWorkshopsTitle),
                  key: const Key('transfer-no-targets'),
                )
              else ...[
                PtDropdown(
                  key: const Key('transfer-target'),
                  label: '${strings(PlatformAdminKeys.workshopsColName)} *',
                  value: selectedName,
                  items: names,
                  onChanged: (name) {
                    if (name == null) return;
                    final match = workshops.firstWhere((w) => w.name == name);
                    setState(() {
                      _targetName = match.name;
                      _targetId = match.id;
                      _targetError = null;
                    });
                  },
                ),
                if (_targetError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _targetError!,
                    style: type.meta.copyWith(color: PtPalette.danger),
                  ),
                ],
                const SizedBox(height: 12),
                PtField(
                  key: const Key('transfer-reason'),
                  label: '${strings(CommonKeys.fieldReason)} *',
                  controller: _reason,
                  focusNode: _reasonFocus,
                  errorText: _reasonError,
                  onChanged: (_) {
                    if (_reasonError != null) {
                      setState(() => _reasonError = null);
                    }
                  },
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  PtButton(
                    key: const Key('transfer-cancel'),
                    label: strings(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  PtButton(
                    key: const Key('transfer-submit'),
                    label: 'Transfer',
                    busy: _busy,
                    onPressed: _busy || names.isEmpty ? null : _submit,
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
