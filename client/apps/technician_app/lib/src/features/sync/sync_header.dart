import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'sync_format.dart';

/// Sync content width cap (header, body, and footer share it).
const double syncContentMaxWidth = 760;

/// Sync screen header (T6): 48px back + "Sync" title, surface chrome
/// with a hairline bottom border, capped at the sync content width.
class SyncHeader extends StatelessWidget {
  const SyncHeader({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(bottom: BorderSide(color: TorquePalette.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: syncContentMaxWidth),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                hPad,
                TorqueTokens.s12,
                hPad,
                TorqueTokens.s12,
              ),
              child: Row(
                children: [
                  TorqueIconButton(
                    key: const Key('sync-back'),
                    icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onPressed: onBack,
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  Expanded(
                    child: Text(
                      t(TechnicianKeys.technicianSyncTitle),
                      style: context.torque.type.section.copyWith(
                        fontSize: 17,
                        height: 22 / 17,
                      ),
                      maxLines: 2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SyncAllSyncedPanel extends StatelessWidget {
  const SyncAllSyncedPanel({required this.syncedCount, super.key});

  final int? syncedCount;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    return Padding(
      key: const Key('sync-all-clear'),
      padding: const EdgeInsets.symmetric(vertical: TorqueTokens.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: TorquePalette.successSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 36,
              color: TorquePalette.success,
            ),
          ),
          const SizedBox(height: TorqueTokens.s16),
          Text(
            t(TechnicianKeys.technicianSyncAllClear),
            style: type.section,
            textAlign: TextAlign.center,
          ),
          if (syncedCount != null) ...[
            const SizedBox(height: TorqueTokens.s8),
            Text(
              syncAppliedLabel(t, syncedCount!),
              style: type.meta.copyWith(color: TorquePalette.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
