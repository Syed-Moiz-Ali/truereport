import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// JC-04: per-technician job-creation override in the staff dossier.
///
/// Tri-state: inherit (null, follows the branch switch), on, off. The override
/// wins over the branch switch when set. Hidden for non-technicians and while
/// the branch switch is unavailable (the "inherit" option needs its value).
/// Labels reuse existing frozen l10n keys - no new UI keys without a loc card.
class StaffCreationOverrideCard extends ConsumerStatefulWidget {
  const StaffCreationOverrideCard({required this.member, super.key});

  final StaffMember member;

  @override
  ConsumerState<StaffCreationOverrideCard> createState() =>
      _StaffCreationOverrideCardState();
}

class _StaffCreationOverrideCardState
    extends ConsumerState<StaffCreationOverrideCard> {
  static const String _inherit = 'INHERIT';
  static const String _on = 'ON';
  static const String _off = 'OFF';

  String? _selection;
  bool _busy = false;
  bool _saved = false;
  bool _failed = false;

  String get _current {
    if (_selection != null) return _selection!;
    final override = widget.member.canCreateJobs;
    if (override == null) return _inherit;
    return override ? _on : _off;
  }

  Future<void> _apply(String selection) async {
    if (_busy || selection == _current) return;
    setState(() {
      _busy = true;
      _saved = false;
      _failed = false;
    });
    try {
      final bool? value = selection == _inherit ? null : selection == _on;
      await ref
          .read(adminApiProvider)
          .setTechnicianCanCreateJobs(widget.member.userId, value);
      ref.invalidate(staffProvider);
      if (!mounted) return;
      setState(() {
        _selection = selection;
        _saved = true;
      });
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
    if (widget.member.role != 'TECHNICIAN') return const SizedBox.shrink();
    final branch = ref.watch(workshopSettingsProvider).asData?.value;
    if (branch == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16),
      child: WsSurface(
        key: const Key('staff-create-jobs-card'),
        header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsCreateTitle)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${t(WorkshopAdminKeys.settingsWorkshop)} · '
              '${branch.technicianCreateJobs ? t(WorkshopAdminKeys.deliveryEnabled) : t(WorkshopAdminKeys.disabled)}',
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
            const SizedBox(height: 12),
            WsSegmented<String>(
              key: const Key('staff-create-jobs-segmented'),
              options: [
                WsSegmentOption(
                  value: _inherit,
                  label: t(WorkshopAdminKeys.settingsWorkshop),
                ),
                WsSegmentOption(
                  value: _on,
                  label: t(WorkshopAdminKeys.reportInUse),
                ),
                WsSegmentOption(
                  value: _off,
                  label: t(WorkshopAdminKeys.reportNotInUse),
                ),
              ],
              value: _current,
              onChanged: _busy ? (_) {} : _apply,
            ),
            if (_failed) ...[
              const SizedBox(height: 12),
              WsBanner(
                key: const Key('staff-create-jobs-error'),
                message: t(WorkshopAdminKeys.actionFailed),
                tone: WsTone.danger,
              ),
            ],
            if (_saved) ...[
              const SizedBox(height: 12),
              WsBanner(
                key: const Key('staff-create-jobs-success'),
                message: t(WorkshopAdminKeys.contentSaved),
                tone: WsTone.success,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
