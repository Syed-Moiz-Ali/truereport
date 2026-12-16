import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import 'atlas/staff_error_messages.dart';
import 'workshop_activity.dart';
import 'workshop_record_sheets.dart';
import 'workshop_status.dart';
import 'workshop_transfer_sheet.dart';

/// Workshop record (`/workshops/:id?tab=overview|staff|activity`) built from
/// Control Room primitives inside [PtShell].
class WorkshopRecordPage extends ConsumerStatefulWidget {
  const WorkshopRecordPage({
    super.key,
    required this.workshopId,
    this.initialTab,
  });

  final String workshopId;
  final String? initialTab;

  @override
  ConsumerState<WorkshopRecordPage> createState() => _WorkshopRecordPageState();
}

class _WorkshopRecordPageState extends ConsumerState<WorkshopRecordPage> {
  late Future<HierarchyWorkshop> _future;
  late String _tab;
  bool _statusBusy = false;
  String? _busyUserId;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _tab = _normalizeTab(widget.initialTab);
    _future = ref.read(platformApiProvider).workshopDetail(widget.workshopId);
  }

  @override
  void didUpdateWidget(covariant WorkshopRecordPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workshopId != widget.workshopId) {
      _refresh();
    }
    final nextTab = _normalizeTab(widget.initialTab);
    if (nextTab != _normalizeTab(oldWidget.initialTab) && nextTab != _tab) {
      _tab = nextTab;
    }
  }

  static String _normalizeTab(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'staff' => 'staff',
      'activity' => 'activity',
      _ => 'overview',
    };
  }

  void _refresh() {
    setState(() {
      _actionError = null;
      _future = ref.read(platformApiProvider).workshopDetail(widget.workshopId);
    });
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _selectTab(String tab) {
    setState(() => _tab = tab);
    final uri = Uri(
      path: '/workshops/${widget.workshopId}',
      queryParameters: <String, String>{'tab': tab},
    ).toString();
    try {
      context.replace(uri);
    } catch (_) {}
  }

  bool _isNotFoundError(Object? error) {
    if (error is DioException && error.response?.statusCode == 404) {
      return true;
    }
    final text = error?.toString().toLowerCase() ?? '';
    return text.contains('not found') || text.contains('404');
  }

  Future<void> _copyContact(UiStrings strings, String email) async {
    await Clipboard.setData(ClipboardData(text: email));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(strings(PlatformAdminKeys.workshopRecordCopied)),
        ),
      );
  }

  Future<void> _toggleWorkshopStatus(
    UiStrings strings,
    HierarchyWorkshop workshop,
  ) async {
    final isActive = workshop.status.toUpperCase() == 'ACTIVE';
    final reason = await showWorkshopReasonSheet(
      context: context,
      strings: strings,
      title: isActive
          ? strings(PlatformAdminKeys.buttonWorkshopDeactivate)
          : strings(PlatformAdminKeys.buttonWorkshopReactivate),
      body: isActive
          ? strings(PlatformAdminKeys.dialogWorkshopDeactivateConfirm)
          : null,
      confirmLabel: isActive
          ? strings(PlatformAdminKeys.buttonWorkshopDeactivate)
          : strings(PlatformAdminKeys.buttonWorkshopReactivate),
      destructive: isActive,
    );
    if (reason == null || !mounted) return;

    setState(() {
      _statusBusy = true;
      _actionError = null;
    });
    try {
      final api = ref.read(platformApiProvider);
      if (isActive) {
        await api.deactivateWorkshop(workshop.id, reason);
      } else {
        await api.reactivateWorkshop(workshop.id, reason);
      }
      ref.invalidate(hierarchyStateProvider);
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              strings(
                isActive
                    ? PlatformAdminKeys.activityActionWorkshopDeactivated
                    : PlatformAdminKeys.activityActionWorkshopReactivated,
              ),
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionError = staffErrorMessage(strings, error));
    } finally {
      if (mounted) setState(() => _statusBusy = false);
    }
  }

  Future<void> _openAddAdmin(
    UiStrings strings,
    HierarchyWorkshop workshop,
  ) async {
    final added = await showWorkshopAddAdminSheet(
      context: context,
      strings: strings,
      workshopId: workshop.id,
    );
    if (added == true && mounted) {
      ref.invalidate(hierarchyStateProvider);
      _refresh();
    }
  }

  Future<void> _openResetPassword(
    UiStrings strings,
    PlatformAccount account,
  ) async {
    final updated = await showWorkshopResetPasswordSheet(
      context: context,
      strings: strings,
      account: account,
    );
    if (updated == true && mounted) {
      ref.invalidate(hierarchyStateProvider);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(strings(PlatformAdminKeys.resetPasswordSuccess)),
          ),
        );
    }
  }

  Future<void> _openTransfer(UiStrings strings, PlatformAccount account) async {
    final moved = await showWorkshopTransferSheet(
      context: context,
      strings: strings,
      account: account,
    );
    if (moved == true && mounted) {
      ref.invalidate(hierarchyStateProvider);
      _refresh();
    }
  }

  Future<void> _toggleStaffStatus(
    UiStrings strings,
    PlatformAccount account,
  ) async {
    final isActive = account.status.toUpperCase() == 'ACTIVE';
    final reason = await showWorkshopReasonSheet(
      context: context,
      strings: strings,
      title: isActive
          ? strings(CommonKeys.buttonDisable)
          : strings(CommonKeys.buttonReactivate),
      body: account.displayName,
      confirmLabel: isActive
          ? strings(CommonKeys.buttonDisable)
          : strings(CommonKeys.buttonReactivate),
      destructive: isActive,
    );
    if (reason == null || !mounted) return;

    setState(() {
      _busyUserId = account.userId;
      _actionError = null;
    });
    try {
      final api = ref.read(platformApiProvider);
      if (isActive) {
        await api.disableUser(account.userId, reason);
      } else {
        await api.reactivateUser(account.userId, reason);
      }
      ref.invalidate(hierarchyStateProvider);
      if (!mounted) return;
      _refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionError = staffErrorMessage(strings, error));
    } finally {
      if (mounted) setState(() => _busyUserId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final subRole = ref.watch(platformSubRoleProvider);
    // M2-04 (§J): OWNER writes everything; BILLING may only suspend or
    // reactivate; SUPPORT_RO and unknown roles are read-only. The server is
    // the real gate; this only keeps impossible actions off the screen.
    final canWrite = subRole?.canWritePlatform ?? false;
    final canSuspend = subRole?.canSuspendOrganisation ?? false;
    final statusCatalog =
        ref.watch(statusesProvider('workshop')).value ??
        const <ReferenceRecord>[];
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;

    return FutureBuilder<HierarchyWorkshop>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return PtShell(
            currentRoute: '/workshops',
            onNavigate: _navigate,
            child: const _RecordLoadingView(),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          if (_isNotFoundError(snapshot.error)) {
            return PtShell(
              currentRoute: '/workshops',
              onNavigate: _navigate,
              child: Padding(
                padding: context.ptGutterInsets.add(
                  const EdgeInsets.symmetric(vertical: 24),
                ),
                child: PtEmpty(
                  key: const Key('workshop-record-not-found'),
                  icon: Icons.storefront_outlined,
                  title: strings(PlatformAdminKeys.workshopRecordNotFound),
                  message: strings(PlatformAdminKeys.emptyWorkshopsBody),
                  action: PtButton(
                    label: strings(CommonKeys.buttonBack),
                    variant: PtButtonVariant.tonal,
                    onPressed: () => _navigate('/workshops'),
                  ),
                ),
              ),
            );
          }
          return PtShell(
            currentRoute: '/workshops',
            onNavigate: _navigate,
            child: Padding(
              padding: context.ptGutterInsets.add(
                const EdgeInsets.symmetric(vertical: 24),
              ),
              child: PtError(
                key: const Key('workshop-record-error'),
                message: strings(CommonKeys.stateError),
                retryLabel: strings(CommonKeys.buttonRetry),
                onRetry: _refresh,
              ),
            ),
          );
        }

        final workshop = snapshot.data!;
        final bottomPad = isDesktop ? 32.0 : 96.0;

        return PtShell(
          currentRoute: '/workshops',
          onNavigate: _navigate,
          floatingAction: !isDesktop && _tab == 'staff' && canWrite
              ? PtFloatingAction(
                  key: const Key('workshop-add-admin-btn'),
                  label: strings(PlatformAdminKeys.workshopAddAdministrator),
                  icon: Icons.person_add_outlined,
                  onPressed: () => _openAddAdmin(strings, workshop),
                )
              : null,
          child: SingleChildScrollView(
            padding: context.ptGutterInsets.add(
              EdgeInsets.only(top: 24, bottom: bottomPad),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _RecordHeader(
                  strings: strings,
                  workshop: workshop,
                  statusCatalog: statusCatalog,
                  statusBusy: _statusBusy,
                  canWrite: canWrite,
                  canSuspend: canSuspend,
                  onBack: () => _navigate('/workshops'),
                  onEdit: () => _navigate('/workshops/${workshop.id}/edit'),
                  onToggleStatus: () =>
                      _toggleWorkshopStatus(strings, workshop),
                  onCopyContact: (email) => _copyContact(strings, email),
                ),
                if (_actionError != null) ...[
                  const SizedBox(height: 12),
                  PtBanner(
                    key: const Key('workshop-record-action-error'),
                    tone: PtTone.danger,
                    message: _actionError!,
                  ),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: PtSegmented<String>(
                      key: const Key('workshop-record-tabs'),
                      values: const <String>['overview', 'staff', 'activity'],
                      selected: _tab,
                      labelOf: (value) => switch (value) {
                        'staff' => strings(
                          PlatformAdminKeys.workshopRecordStaff,
                        ),
                        'activity' => strings(
                          PlatformAdminKeys.workshopRecordActivity,
                        ),
                        _ => strings(PlatformAdminKeys.workshopRecordOverview),
                      },
                      onChanged: _selectTab,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                switch (_tab) {
                  'staff' => _StaffTab(
                    strings: strings,
                    workshop: workshop,
                    busyUserId: _busyUserId,
                    canWrite: canWrite,
                    onAddAdmin: () => _openAddAdmin(strings, workshop),
                    onResetPassword: (a) => _openResetPassword(strings, a),
                    onToggleStatus: (a) => _toggleStaffStatus(strings, a),
                    onTransfer: (a) => _openTransfer(strings, a),
                  ),
                  'activity' => _ActivityTab(
                    strings: strings,
                    workshopId: workshop.id,
                  ),
                  _ => _OverviewTab(
                    strings: strings,
                    workshop: workshop,
                    statusCatalog: statusCatalog,
                  ),
                },
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RecordHeader extends ConsumerWidget {
  const _RecordHeader({
    required this.strings,
    required this.workshop,
    required this.statusCatalog,
    required this.statusBusy,
    required this.canWrite,
    required this.canSuspend,
    required this.onBack,
    required this.onEdit,
    required this.onToggleStatus,
    required this.onCopyContact,
  });

  final UiStrings strings;
  final HierarchyWorkshop workshop;
  final List<ReferenceRecord> statusCatalog;
  final bool statusBusy;
  final bool canWrite;
  final bool canSuspend;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final VoidCallback onToggleStatus;
  final ValueChanged<String> onCopyContact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final isDesktop = MediaQuery.sizeOf(context).width >= PtBreakpoints.tablet;
    final isActive = workshop.status.toUpperCase() == 'ACTIVE';
    final statusRecord = referenceRecordForStatus(
      statusCatalog,
      workshop.status,
    );
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        workshopStatusLabel(ref, workshop.status);
    final statusTone = ptToneFromString(statusRecord?.tone);
    final email = (workshop.contactEmail ?? '').trim();

    final identityBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            PtIconButton(
              key: const Key('workshop-record-back'),
              icon: Icons.arrow_back_rounded,
              semanticLabel: strings(CommonKeys.buttonBack),
              onPressed: onBack,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                workshop.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: type.display,
              ),
            ),
            const SizedBox(width: 10),
            PtPill(
              key: const Key('workshop-record-status-pill'),
              label: statusLabel,
              tone: statusTone,
            ),
          ],
        ),
        if (email.isNotEmpty) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 50),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.meta,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                PtIconButton(
                  key: const Key('workshop-record-copy-contact'),
                  icon: Icons.copy_rounded,
                  semanticLabel: strings(CommonKeys.buttonCopy),
                  onPressed: () => onCopyContact(email),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    final actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (canWrite)
          PtButton(
            key: const Key('workshop-record-edit'),
            label: strings(PlatformAdminKeys.pageWorkshopsEdit),
            icon: Icons.edit_outlined,
            variant: PtButtonVariant.tonal,
            onPressed: onEdit,
          ),
        if (canSuspend)
          PtButton(
            key: const Key('workshop-record-toggle-status'),
            label: strings(
              isActive
                  ? PlatformAdminKeys.buttonWorkshopDeactivate
                  : PlatformAdminKeys.buttonWorkshopReactivate,
            ),
            variant: isActive
                ? PtButtonVariant.danger
                : PtButtonVariant.primary,
            busy: statusBusy,
            onPressed: statusBusy ? null : onToggleStatus,
          ),
      ],
    );

    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [identityBlock, const SizedBox(height: 12), actions],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: identityBlock),
        const SizedBox(width: 16),
        actions,
      ],
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({
    required this.strings,
    required this.workshop,
    required this.statusCatalog,
  });

  final UiStrings strings;
  final HierarchyWorkshop workshop;
  final List<ReferenceRecord> statusCatalog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;
    final statusRecord = referenceRecordForStatus(
      statusCatalog,
      workshop.status,
    );
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        workshopStatusLabel(ref, workshop.status);
    final branch = (workshop.branchName ?? '').trim();
    final email = (workshop.contactEmail ?? '').trim();
    final template = (workshop.initialTemplate ?? '').trim();

    final countsBand = PtSurface(
      key: const Key('workshop-overview-counts'),
      child: isWide
          ? Row(
              children: [
                Expanded(
                  child: _CountMetric(
                    label: strings(PlatformAdminKeys.sectionWorkshopAdmins),
                    value: '${workshop.admins.length}',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _CountMetric(
                    label: strings(
                      PlatformAdminKeys.sectionWorkshopTechnicians,
                    ),
                    value: '${workshop.technicians.length}',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _CountMetric(
                    label: strings(
                      PlatformAdminKeys.sectionWorkshopPendingInvitations,
                    ),
                    value: '${workshop.pendingInvitations.length}',
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CountMetric(
                  label: strings(PlatformAdminKeys.sectionWorkshopAdmins),
                  value: '${workshop.admins.length}',
                ),
                const Divider(height: 20, color: PtPalette.border),
                _CountMetric(
                  label: strings(PlatformAdminKeys.sectionWorkshopTechnicians),
                  value: '${workshop.technicians.length}',
                ),
                const Divider(height: 20, color: PtPalette.border),
                _CountMetric(
                  label: strings(
                    PlatformAdminKeys.sectionWorkshopPendingInvitations,
                  ),
                  value: '${workshop.pendingInvitations.length}',
                ),
              ],
            ),
    );

    final factsCard = PtSurface(
      key: const Key('workshop-overview-facts'),
      header: Text(
        strings(PlatformAdminKeys.sectionWorkshopIdentity),
        style: type.panelTitle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (branch.isNotEmpty) ...[
            _FactLine(
              label: strings(PlatformAdminKeys.fieldWorkshopBranch),
              value: branch,
            ),
            const Divider(height: 20, color: PtPalette.border),
          ],
          _FactLine(
            label: strings(PlatformAdminKeys.fieldWorkshopContactEmail),
            value: email.isNotEmpty ? email : '—',
            ltr: true,
          ),
          const Divider(height: 20, color: PtPalette.border),
          _FactLine(
            label: strings(PlatformAdminKeys.workshopsColStatus),
            value: statusLabel,
          ),
          if (template.isNotEmpty) ...[
            const Divider(height: 20, color: PtPalette.border),
            _FactLine(
              label: strings(PlatformAdminKeys.sectionWorkshopInitialTemplate),
              value: template,
            ),
          ],
          const Divider(height: 20, color: PtPalette.border),
          _FactLine(
            label: strings(PlatformAdminKeys.workshopRecordAutoSync),
            value: workshop.autoSyncMasterCatalog
                ? strings(PlatformAdminKeys.taxonomyYes)
                : strings(PlatformAdminKeys.taxonomyNo),
          ),
        ],
      ),
    );

    final adminsGroup = _OverviewPeopleCard(
      key: const Key('workshop-overview-admins'),
      title: strings(PlatformAdminKeys.sectionWorkshopAdmins),
      accounts: workshop.admins,
      roleLabel: strings(PlatformAdminKeys.activityRoleWorkshopAdmin),
      emptyTitle: strings(PlatformAdminKeys.emptyWorkshopAdminsTitle),
      emptyBody: strings(PlatformAdminKeys.emptyWorkshopAdminsBody),
    );

    final techsGroup = _OverviewPeopleCard(
      key: const Key('workshop-overview-technicians'),
      title: strings(PlatformAdminKeys.sectionWorkshopTechnicians),
      accounts: workshop.technicians,
      roleLabel: strings(PlatformAdminKeys.activityRoleTechnician),
      emptyTitle: strings(PlatformAdminKeys.emptyWorkshopTechniciansTitle),
      emptyBody: strings(PlatformAdminKeys.emptyWorkshopTechniciansBody),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        countsBand,
        const SizedBox(height: 16),
        factsCard,
        const SizedBox(height: 16),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: adminsGroup),
              const SizedBox(width: 16),
              Expanded(child: techsGroup),
            ],
          )
        else ...[
          adminsGroup,
          const SizedBox(height: 16),
          techsGroup,
        ],
      ],
    );
  }
}

class _CountMetric extends StatelessWidget {
  const _CountMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.meta),
        const SizedBox(height: 4),
        Text(value, style: type.stat),
      ],
    );
  }
}

class _FactLine extends StatelessWidget {
  const _FactLine({required this.label, required this.value, this.ltr = false});

  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final valWidget = Text(
      value,
      style: type.body.copyWith(fontWeight: FontWeight.w600),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: Text(label, style: type.meta)),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ltr
                ? Directionality(
                    textDirection: TextDirection.ltr,
                    child: valWidget,
                  )
                : valWidget,
          ),
        ),
      ],
    );
  }
}

class _OverviewPeopleCard extends StatelessWidget {
  const _OverviewPeopleCard({
    required this.title,
    required this.accounts,
    required this.roleLabel,
    required this.emptyTitle,
    required this.emptyBody,
    super.key,
  });

  final String title;
  final List<PlatformAccount> accounts;
  final String roleLabel;
  final String emptyTitle;
  final String emptyBody;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSurface(
      header: PtSectionHeader(
        title: title,
        trailing: PtPill(label: '${accounts.length}', showDot: false),
      ),
      child: accounts.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(emptyTitle, style: type.cardTitle),
                const SizedBox(height: 4),
                Text(emptyBody, style: type.meta),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < accounts.length; i++) ...[
                  if (i > 0) const Divider(height: 20, color: PtPalette.border),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              accounts[i].displayName,
                              style: type.cardTitle,
                            ),
                            const SizedBox(height: 2),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                accounts[i].emailMasked.isNotEmpty
                                    ? accounts[i].emailMasked
                                    : accounts[i].email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.micro,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      PtPill(label: roleLabel, showDot: false),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

class _StaffTab extends ConsumerWidget {
  const _StaffTab({
    required this.strings,
    required this.workshop,
    required this.busyUserId,
    required this.canWrite,
    required this.onAddAdmin,
    required this.onResetPassword,
    required this.onToggleStatus,
    required this.onTransfer,
  });

  final UiStrings strings;
  final HierarchyWorkshop workshop;
  final String? busyUserId;
  final bool canWrite;
  final VoidCallback onAddAdmin;
  final ValueChanged<PlatformAccount> onResetPassword;
  final ValueChanged<PlatformAccount> onToggleStatus;
  final ValueChanged<PlatformAccount> onTransfer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isActive = workshop.status.toUpperCase() == 'ACTIVE';
    final isDesktop = MediaQuery.sizeOf(context).width >= PtBreakpoints.tablet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isDesktop && canWrite) ...[
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: PtButton(
              key: const Key('workshop-add-admin-btn'),
              label: strings(PlatformAdminKeys.workshopAddAdministrator),
              icon: Icons.person_add_outlined,
              variant: isActive
                  ? PtButtonVariant.primary
                  : PtButtonVariant.tonal,
              onPressed: onAddAdmin,
            ),
          ),
          const SizedBox(height: 16),
        ],
        _StaffGroupCard(
          key: const Key('workshop-staff-admins'),
          strings: strings,
          title: strings(PlatformAdminKeys.sectionWorkshopAdmins),
          accounts: workshop.admins,
          emptyTitle: strings(PlatformAdminKeys.emptyWorkshopAdminsTitle),
          emptyBody: strings(PlatformAdminKeys.emptyWorkshopAdminsBody),
          busyUserId: busyUserId,
          onResetPassword: canWrite ? onResetPassword : null,
          onToggleStatus: canWrite ? onToggleStatus : null,
          onTransfer: canWrite ? onTransfer : null,
        ),
        const SizedBox(height: 16),
        _StaffGroupCard(
          key: const Key('workshop-staff-technicians'),
          strings: strings,
          title: strings(PlatformAdminKeys.sectionWorkshopTechnicians),
          accounts: workshop.technicians,
          emptyTitle: strings(PlatformAdminKeys.emptyWorkshopTechniciansTitle),
          emptyBody: strings(PlatformAdminKeys.emptyWorkshopTechniciansBody),
          busyUserId: busyUserId,
          onResetPassword: canWrite ? onResetPassword : null,
          onToggleStatus: canWrite ? onToggleStatus : null,
          onTransfer: canWrite ? onTransfer : null,
        ),
        const SizedBox(height: 16),
        _StaffGroupCard(
          key: const Key('workshop-staff-pending'),
          strings: strings,
          title: strings(PlatformAdminKeys.sectionWorkshopPendingInvitations),
          accounts: workshop.pendingInvitations,
          emptyTitle: strings(
            PlatformAdminKeys.emptyWorkshopPendingInvitationsTitle,
          ),
          emptyBody: strings(
            PlatformAdminKeys.emptyWorkshopPendingInvitationsBody,
          ),
          busyUserId: busyUserId,
          onToggleStatus: canWrite ? onToggleStatus : null,
        ),
      ],
    );
  }
}

class _StaffGroupCard extends ConsumerWidget {
  const _StaffGroupCard({
    required this.strings,
    required this.title,
    required this.accounts,
    required this.emptyTitle,
    required this.emptyBody,
    required this.busyUserId,
    required this.onToggleStatus,
    this.onResetPassword,
    this.onTransfer,
    super.key,
  });

  final UiStrings strings;
  final String title;
  final List<PlatformAccount> accounts;
  final String emptyTitle;
  final String emptyBody;
  final String? busyUserId;
  final ValueChanged<PlatformAccount>? onToggleStatus;
  final ValueChanged<PlatformAccount>? onResetPassword;
  final ValueChanged<PlatformAccount>? onTransfer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final statusCatalog =
        ref.watch(statusesProvider('workshop')).value ??
        const <ReferenceRecord>[];

    return PtSurface(
      header: PtSectionHeader(
        title: title,
        trailing: PtPill(label: '${accounts.length}', showDot: false),
      ),
      child: accounts.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(emptyTitle, style: type.cardTitle),
                const SizedBox(height: 4),
                Text(emptyBody, style: type.meta),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < accounts.length; i++) ...[
                  if (i > 0) const Divider(height: 24, color: PtPalette.border),
                  _StaffMemberRow(
                    strings: strings,
                    account: accounts[i],
                    statusCatalog: statusCatalog,
                    busy: busyUserId == accounts[i].userId,
                    onResetPassword: onResetPassword == null
                        ? null
                        : () => onResetPassword!(accounts[i]),
                    onToggleStatus: onToggleStatus == null
                        ? null
                        : () => onToggleStatus!(accounts[i]),
                    onTransfer:
                        onTransfer == null || accounts[i].workshopId == null
                        ? null
                        : () => onTransfer!(accounts[i]),
                  ),
                ],
              ],
            ),
    );
  }
}

class _StaffMemberRow extends ConsumerWidget {
  const _StaffMemberRow({
    required this.strings,
    required this.account,
    required this.statusCatalog,
    required this.busy,
    required this.onToggleStatus,
    this.onResetPassword,
    this.onTransfer,
  });

  final UiStrings strings;
  final PlatformAccount account;
  final List<ReferenceRecord> statusCatalog;
  final bool busy;
  final VoidCallback? onResetPassword;
  final VoidCallback? onToggleStatus;
  final VoidCallback? onTransfer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final isActive = account.status.toUpperCase() == 'ACTIVE';
    final statusRecord = referenceRecordForStatus(
      statusCatalog,
      account.status,
    );
    final statusLabel =
        referenceStatusLabelFrom(strings, statusRecord) ??
        workshopMemberStatusLabel(ref, account.status);
    final statusTone = ptToneFromString(statusRecord?.tone);
    final email = account.emailMasked.isNotEmpty
        ? account.emailMasked
        : account.email;
    final roleLabel = auditRoleLabel(strings, account.role);
    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;

    final avatar = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: PtPalette.accentSoft,
        borderRadius: BorderRadius.circular(PtShape.control),
      ),
      child: Text(
        _initials(account.displayName),
        style: type.cardTitle.copyWith(color: PtPalette.accent),
      ),
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(account.displayName, style: type.cardTitle),
        const SizedBox(height: 2),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            email,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.micro,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            PtPill(label: roleLabel, showDot: false),
            PtPill(label: statusLabel, tone: statusTone),
          ],
        ),
      ],
    );

    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (onResetPassword != null)
          PtButton(
            key: Key('staff-reset-${account.userId}'),
            label: strings(PlatformAdminKeys.workshopRecordResetPassword),
            variant: PtButtonVariant.ghost,
            onPressed: busy ? null : onResetPassword,
          ),
        if (onTransfer != null)
          PtButton(
            key: Key('staff-transfer-${account.userId}'),
            label: 'Transfer',
            variant: PtButtonVariant.ghost,
            onPressed: busy ? null : onTransfer,
          ),
        if (onToggleStatus != null)
          PtButton(
            key: Key('staff-toggle-${account.userId}'),
            label: strings(
              isActive ? CommonKeys.buttonDisable : CommonKeys.buttonReactivate,
            ),
            variant: isActive ? PtButtonVariant.danger : PtButtonVariant.tonal,
            busy: busy,
            onPressed: busy ? null : onToggleStatus,
          ),
      ],
    );

    if (!isWide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar,
              const SizedBox(width: 12),
              Expanded(child: info),
            ],
          ),
          const SizedBox(height: 12),
          actions,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        avatar,
        const SizedBox(width: 12),
        Expanded(child: info),
        const SizedBox(width: 12),
        actions,
      ],
    );
  }
}

class _ActivityTab extends ConsumerWidget {
  const _ActivityTab({required this.strings, required this.workshopId});

  final UiStrings strings;
  final String workshopId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.ptType;
    final eventsAsync = ref.watch(auditEventsProvider);

    return eventsAsync.when(
      loading: () => const PtSurface(
        key: Key('workshop-activity-loading'),
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PtSkeleton(height: 20),
            SizedBox(height: 12),
            PtSkeleton(height: 20),
            SizedBox(height: 12),
            PtSkeleton(height: 20),
          ],
        ),
      ),
      error: (_, _) => PtError(
        key: const Key('workshop-activity-error'),
        message: strings(CommonKeys.stateError),
        retryLabel: strings(CommonKeys.buttonRetry),
        onRetry: () => ref.invalidate(auditEventsProvider),
      ),
      data: (all) {
        final filtered = all
            .where(
              (event) =>
                  event.entityId == workshopId ||
                  event.metadataJson.contains(workshopId),
            )
            .toList(growable: false);

        if (filtered.isEmpty) {
          return PtEmpty(
            key: const Key('workshop-activity-empty'),
            icon: Icons.history_toggle_off_rounded,
            title: strings(PlatformAdminKeys.workshopRecordActivityEmpty),
            message: strings(PlatformAdminKeys.tabWorkshopActivity),
          );
        }

        final localeName = Localizations.localeOf(context).toLanguageTag();
        return PtSurface(
          key: const Key('workshop-activity-list'),
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < filtered.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: PtPalette.border,
                  ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auditActionLabel(strings, filtered[i].action),
                              style: type.cardTitle,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              auditRoleLabel(strings, filtered[i].actorRole),
                              style: type.meta,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Tooltip(
                        message: auditTimestampLabel(
                          filtered[i].occurredAt,
                          localeName,
                        ),
                        child: Text(
                          _relativeTime(strings, filtered[i].occurredAt),
                          style: type.micro,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _RecordLoadingView extends StatelessWidget {
  const _RecordLoadingView();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const Key('workshop-record-loading'),
      padding: context.ptGutterInsets.add(
        const EdgeInsets.symmetric(vertical: 24),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtSkeleton(height: 36, width: 260),
          SizedBox(height: 16),
          PtSkeleton(height: 44, width: 320, radius: PtShape.pill),
          SizedBox(height: 16),
          PtSurface(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PtSkeleton(height: 24),
                SizedBox(height: 14),
                PtSkeleton(height: 24),
                SizedBox(height: 14),
                PtSkeleton(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

String _relativeTime(UiStrings strings, String raw) {
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return '—';
  final diff = DateTime.now().toUtc().difference(parsed.toUtc());
  if (diff.inMinutes < 1) return strings(PlatformAdminKeys.dashJustNow);
  if (diff.inHours < 1) {
    return strings(PlatformAdminKeys.dashMinutesAgo, {
      'count': '${diff.inMinutes}',
    });
  }
  if (diff.inDays < 1) {
    return strings(PlatformAdminKeys.dashHoursAgo, {
      'count': '${diff.inHours}',
    });
  }
  return strings(PlatformAdminKeys.dashDaysAgo, {'count': '${diff.inDays}'});
}
