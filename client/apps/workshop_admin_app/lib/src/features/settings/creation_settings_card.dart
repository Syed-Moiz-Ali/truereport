import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// JC-04: branch switch for technician job creation.
///
/// Hidden while the setting is loading or unavailable (same honest pattern as
/// the delivery card), so an unreachable server never renders a misleading
/// toggle. The label reuses existing frozen l10n keys (the localization oracle
/// is frozen - no new UI keys without a loc card).
class CreationSettingsCard extends ConsumerStatefulWidget {
  const CreationSettingsCard({super.key});

  @override
  ConsumerState<CreationSettingsCard> createState() =>
      _CreationSettingsCardState();
}

class _CreationSettingsCardState extends ConsumerState<CreationSettingsCard> {
  bool? _draft;
  bool _busy = false;
  bool _saved = false;
  bool _failed = false;

  Future<void> _save(bool value) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _saved = false;
      _failed = false;
    });
    try {
      await ref.read(adminApiProvider).updateTechnicianCreateJobs(value);
      ref.invalidate(workshopSettingsProvider);
      if (!mounted) return;
      setState(() {
        _draft = null;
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
    final settings = ref.watch(workshopSettingsProvider).asData?.value;
    if (settings == null) return const SizedBox.shrink();
    final value = _draft ?? settings.technicianCreateJobs;
    final changed = value != settings.technicianCreateJobs;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16),
      child: WsSurface(
        key: const Key('settings-create-jobs-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            WsSectionHeader(title: t(WorkshopAdminKeys.settingsPreferences)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${t(WorkshopAdminKeys.roleTechnician)} · '
                    '${t(WorkshopAdminKeys.jobsCreateTitle)}',
                    style: type.body.copyWith(color: WsPalette.ink),
                  ),
                ),
                const SizedBox(width: 12),
                Switch(
                  key: const Key('settings-create-jobs-switch'),
                  value: value,
                  activeThumbColor: WsPalette.card,
                  activeTrackColor: WsPalette.accent,
                  onChanged: _busy
                      ? null
                      : (next) => setState(() {
                          _draft = next;
                          _saved = false;
                          _failed = false;
                        }),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: WsPill(
                label: value
                    ? t(WorkshopAdminKeys.deliveryEnabled)
                    : t(WorkshopAdminKeys.disabled),
                tone: value ? WsTone.success : WsTone.neutral,
                showDot: false,
              ),
            ),
            if (_failed) ...[
              const SizedBox(height: 12),
              WsBanner(
                key: const Key('settings-create-jobs-error'),
                message: t(WorkshopAdminKeys.actionFailed),
                tone: WsTone.danger,
              ),
            ],
            if (_saved) ...[
              const SizedBox(height: 12),
              WsBanner(
                key: const Key('settings-create-jobs-success'),
                message: t(WorkshopAdminKeys.contentSaved),
                tone: WsTone.success,
              ),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: WsButton(
                key: const Key('settings-create-jobs-save'),
                label: t(WorkshopAdminKeys.save),
                loading: _busy,
                onPressed: changed && !_busy ? () => _save(value) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
