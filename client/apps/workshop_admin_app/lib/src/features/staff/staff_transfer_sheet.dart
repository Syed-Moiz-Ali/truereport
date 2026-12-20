import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/features/staff/staff_transfer_panels.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Opens the M2-06 transfer cockpit for [member]. Returns true when the
/// transfer succeeded so the caller can refresh the roster.
Future<bool?> showStaffTransferSheet({
  required BuildContext context,
  required StaffMember member,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _StaffTransferSheet(member: member),
  );
}

/// Transfer entry on the staff dossier. Only an active technician can be
/// moved; the sheet itself asks the server for the scoped branch list and the
/// outstanding-work review (the server is the authorisation gate).
class StaffTransferCard extends ConsumerWidget {
  const StaffTransferCard({required this.member, super.key});

  final StaffMember member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final session = ref.watch(authControllerProvider).value;
    final branch = _activeBranchName(session);
    return WsSurface(
      key: const Key('staff-transfer-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.transfer)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            branch == null
                ? t(WorkshopAdminKeys.wsBranch)
                : '${t(WorkshopAdminKeys.wsBranch)} · $branch',
            style: context.wsType.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 12),
          WsButton(
            key: Key('staff-transfer-${member.userId}'),
            label: t(WorkshopAdminKeys.transfer),
            variant: WsButtonVariant.tonal,
            expand: true,
            onPressed: () async {
              final moved = await showStaffTransferSheet(
                context: context,
                member: member,
              );
              if (moved == true) {
                ref.invalidate(staffProvider);
              }
            },
          ),
        ],
      ),
    );
  }

  static String? _activeBranchName(Session? session) {
    if (session == null) return null;
    final active = session.activeWorkshopId;
    for (final membership in session.memberships) {
      if (membership.workshopId == active) return membership.workshopName;
    }
    return session.memberships.isEmpty
        ? null
        : session.memberships.first.workshopName;
  }
}

class _StaffTransferSheet extends ConsumerStatefulWidget {
  const _StaffTransferSheet({required this.member});

  final StaffMember member;

  @override
  ConsumerState<_StaffTransferSheet> createState() =>
      _StaffTransferSheetState();
}

class _StaffTransferSheetState extends ConsumerState<_StaffTransferSheet> {
  final _reason = TextEditingController();
  String? _targetId;
  String? _targetError;
  String? _reasonError;
  String? _serverError;
  bool _busy = false;
  bool _done = false;
  String _doneReason = '';
  String _doneTarget = '';

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = UiStrings.of(context);
    final reason = _reason.text.trim();
    setState(() {
      _targetError = _targetId == null
          ? t(CommonKeys.validationRequiredField)
          : null;
      _reasonError = reason.isEmpty
          ? t(WorkshopAdminKeys.commonReasonRequired)
          : null;
      _serverError = null;
    });
    if (_targetId == null || reason.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(adminApiProvider)
          .transferStaff(widget.member.userId, _targetId!, reason);
      if (!mounted) return;
      setState(() {
        _done = true;
        _doneReason = reason;
        _doneTarget = _targetId!;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _serverError = t(WorkshopAdminKeys.actionFailed));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: WsSheet(
        key: const Key('staff-transfer-sheet'),
        title: t(WorkshopAdminKeys.transfer),
        body: _done ? _success(t) : _review(t),
        actions: _done
            ? WsButton(
                key: const Key('transfer-done'),
                label: t(WorkshopAdminKeys.done),
                variant: WsButtonVariant.primary,
                onPressed: () => Navigator.of(context).pop(true),
              )
            : Row(
                children: [
                  Expanded(
                    child: WsButton(
                      key: const Key('transfer-cancel'),
                      label: t(WorkshopAdminKeys.cancel),
                      variant: WsButtonVariant.ghost,
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: WsButton(
                      key: const Key('transfer-submit'),
                      label: t(WorkshopAdminKeys.transfer),
                      variant: WsButtonVariant.primary,
                      loading: _busy,
                      onPressed: _busy ? null : _submit,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _review(UiStrings t) {
    final summaryAsync = ref.watch(
      transferSummaryProvider(widget.member.userId),
    );
    final branchesAsync = ref.watch(transferBranchesProvider);
    final summary = summaryAsync.asData?.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.member.displayName,
          style: context.wsType.cardTitle.copyWith(color: WsPalette.ink),
        ),
        if (summary != null) ...[
          const SizedBox(height: 2),
          Text(
            '${t(WorkshopAdminKeys.wsBranch)} · ${summary.currentWorkshopName}',
            style: context.wsType.meta.copyWith(color: WsPalette.muted),
          ),
        ],
        const SizedBox(height: 16),
        summaryAsync.when(
          loading: () =>
              const WsSkeleton(key: Key('transfer-summary-loading'), lines: 3),
          error: (_, _) => WsError(
            key: const Key('transfer-summary-error'),
            message: t(WorkshopAdminKeys.commonLoadFailed),
            retryLabel: t(WorkshopAdminKeys.retryAction),
            onRetry: () =>
                ref.invalidate(transferSummaryProvider(widget.member.userId)),
          ),
          data: (value) => TransferOutstandingPanel(summary: value),
        ),
        const SizedBox(height: 16),
        WsSectionHeader(title: t(WorkshopAdminKeys.wsBranch)),
        const SizedBox(height: 8),
        branchesAsync.when(
          loading: () =>
              const WsSkeleton(key: Key('transfer-branches-loading'), lines: 2),
          error: (_, _) => WsError(
            key: const Key('transfer-branches-error'),
            message: t(WorkshopAdminKeys.commonLoadFailed),
            retryLabel: t(WorkshopAdminKeys.retryAction),
            onRetry: () => ref.invalidate(transferBranchesProvider),
          ),
          data: (branches) {
            final targets = branches
                .where((branch) => branch.id != summary?.currentWorkshopId)
                .toList(growable: false);
            if (targets.isEmpty) {
              return WsBanner(
                key: const Key('transfer-no-targets'),
                message: t(CommonKeys.emptySearch),
                tone: WsTone.info,
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < targets.length; i++)
                  WsRowTile(
                    key: Key('transfer-target-${targets[i].id}'),
                    title: Text(targets[i].name),
                    selected: _targetId == targets[i].id,
                    showDivider: i < targets.length - 1,
                    trailing: Icon(
                      _targetId == targets[i].id
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      size: 20,
                      color: _targetId == targets[i].id
                          ? WsPalette.accent
                          : WsPalette.muted,
                    ),
                    onTap: () => setState(() {
                      _targetId = targets[i].id;
                      _targetError = null;
                    }),
                  ),
              ],
            );
          },
        ),
        if (_targetError != null) ...[
          const SizedBox(height: 6),
          Text(
            _targetError!,
            style: context.wsType.meta.copyWith(color: WsPalette.danger),
          ),
        ],
        const SizedBox(height: 16),
        WsField(
          key: const Key('transfer-reason'),
          label: '${t(CommonKeys.fieldReason)} *',
          controller: _reason,
          errorText: _reasonError,
          onChanged: (value) {
            if (value.length > 255) {
              _reason.value = TextEditingValue(
                text: value.substring(0, 255),
                selection: const TextSelection.collapsed(offset: 255),
              );
            }
            if (_reasonError != null) setState(() => _reasonError = null);
          },
        ),
        const SizedBox(height: 16),
        WsSurface(
          key: const Key('transfer-consequences'),
          tone: WsSurfaceTone.sunken,
          header: WsSectionHeader(title: t(WorkshopAdminKeys.auditHistory)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TransferConsequence(
                icon: Icons.logout,
                label: t(WorkshopAdminKeys.signOut),
              ),
              TransferConsequence(
                icon: Icons.history,
                label: summary == null
                    ? t(WorkshopAdminKeys.jobsHistory)
                    : '${t(WorkshopAdminKeys.jobsHistory)} · ${summary.currentWorkshopName}',
              ),
              TransferConsequence(
                icon: Icons.phonelink_erase_outlined,
                label: t(WorkshopAdminKeys.offlineBanner),
              ),
            ],
          ),
        ),
        if (_serverError != null) ...[
          const SizedBox(height: 12),
          WsBanner(
            key: const Key('transfer-error'),
            message: _serverError!,
            tone: WsTone.danger,
          ),
        ],
      ],
    );
  }

  Widget _success(UiStrings t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WsBanner(
          key: const Key('transfer-success'),
          message: t(WorkshopAdminKeys.contentSaved),
          tone: WsTone.success,
        ),
        const SizedBox(height: 16),
        WsSurface(
          tone: WsSurfaceTone.sunken,
          header: WsSectionHeader(title: t(WorkshopAdminKeys.auditHistory)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TransferConsequence(
                icon: Icons.swap_horiz,
                label: '${t(WorkshopAdminKeys.transfer)} · $_doneTarget',
              ),
              TransferConsequence(
                icon: Icons.notes,
                label: '${t(CommonKeys.fieldReason)} · $_doneReason',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
