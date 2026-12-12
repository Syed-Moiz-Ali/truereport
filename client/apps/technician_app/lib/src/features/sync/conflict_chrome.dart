import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/bay_job_tile.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Which resolution outcome is in flight.
enum ConflictChoice { server, mine }

/// Resolved-state confirmation (T6): emerald check, what was chosen,
/// and the "Back to sync" primary.
class ConflictResolvedPanel extends StatelessWidget {
  const ConflictResolvedPanel({
    required this.message,
    required this.onBackToSync,
    super.key,
  });

  final String message;
  final VoidCallback onBackToSync;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(TorqueTokens.s24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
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
                  ),
                  const SizedBox(height: TorqueTokens.s16),
                  Text(
                    message,
                    key: const Key('conflict-resolved-note'),
                    style: type.section,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: TorqueTokens.s24),
                  TorqueButton(
                    key: const Key('conflict-back-to-sync'),
                    label: t(TechnicianKeys.technicianBackToSync),
                    expand: true,
                    onPressed: onBackToSync,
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

/// Pinned conflict actions (T6): consequence line + tonal
/// "Use server version", then (only when a local payload exists to
/// re-queue) consequence line + primary "Keep my version".
class ConflictFooter extends StatelessWidget {
  const ConflictFooter({
    required this.keepMineAvailable,
    required this.busyChoice,
    required this.onUseServer,
    required this.onKeepMine,
    this.error,
    super.key,
  });

  final String? error;
  final bool keepMineAvailable;
  final ConflictChoice? busyChoice;
  final VoidCallback onUseServer;
  final VoidCallback onKeepMine;

  static const double maxWidth = 960;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;
    final busy = busyChoice != null;
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(top: BorderSide(color: TorquePalette.border)),
      ),
      padding: EdgeInsetsDirectional.fromSTEB(
        hPad,
        TorqueTokens.s8,
        hPad,
        TorqueTokens.s8,
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (error != null) ...[
                  TorqueBanner(
                    key: const Key('conflict-error-note'),
                    message: error!,
                    tone: TorqueBannerTone.danger,
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                ],
                Text(
                  t(TechnicianKeys.technicianConflictServerNote),
                  style: type.meta.copyWith(color: TorquePalette.muted),
                ),
                const SizedBox(height: TorqueTokens.s8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: TorqueButton(
                      key: const Key('conflict-use-server'),
                      label: t(TechnicianKeys.technicianConflictUseServer),
                      variant: TorqueButtonVariant.tonal,
                      expand: true,
                      loading: busyChoice == ConflictChoice.server,
                      onPressed: busy ? null : onUseServer,
                    ),
                  ),
                ),
                if (keepMineAvailable) ...[
                  const SizedBox(height: TorqueTokens.s12),
                  Text(
                    t(TechnicianKeys.technicianConflictMineNote),
                    style: type.meta.copyWith(color: TorquePalette.muted),
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TorqueButton(
                        key: const Key('conflict-keep-mine'),
                        label: t(TechnicianKeys.technicianConflictKeepMine),
                        expand: true,
                        loading: busyChoice == ConflictChoice.mine,
                        onPressed: busy ? null : onKeepMine,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Conflict screen frame (T6): surface header (back, vehicle 17/22,
/// plate pill, muted item/reference meta — stacked at high scale),
/// scrollable body, optional pinned footer.
class ConflictFrame extends StatelessWidget {
  const ConflictFrame({
    required this.hPad,
    required this.rtl,
    required this.body,
    this.title = '',
    this.plate = '',
    this.meta = '',
    this.footer,
    super.key,
  });

  static const double maxWidth = 960;

  final double hPad;
  final bool rtl;
  final String title;
  final String plate;
  final String meta;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final hasMeta = plate.trim().isNotEmpty || meta.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: TorquePalette.surface,
              border: Border(bottom: BorderSide(color: TorquePalette.border)),
            ),
            child: SafeArea(
              bottom: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxWidth),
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
                          key: const Key('conflict-back'),
                          icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
                          tooltip: MaterialLocalizations.of(context)
                              .backButtonTooltip,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: TorqueTokens.s8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                style: highScale
                                    ? type.meta.copyWith(
                                        fontSize: 13,
                                        height: 18 / 13,
                                        fontWeight: FontWeight.w600,
                                        color: TorquePalette.ink,
                                      )
                                    : type.section.copyWith(
                                        fontSize: 17,
                                        height: 22 / 17,
                                      ),
                                maxLines: 2,
                              ),
                              if (hasMeta) ...[
                                const SizedBox(height: TorqueTokens.s4),
                                if (highScale)
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (plate.trim().isNotEmpty)
                                        BayPlatePill(text: plate.trim()),
                                      if (plate.trim().isNotEmpty &&
                                          meta.trim().isNotEmpty)
                                        const SizedBox(height: TorqueTokens.s4),
                                      if (meta.trim().isNotEmpty)
                                        Text(
                                          meta.trim(),
                                          style: type.meta.copyWith(
                                            color: TorquePalette.muted,
                                          ),
                                          maxLines: 2,
                                        ),
                                    ],
                                  )
                                else
                                  Row(
                                    children: [
                                      if (plate.trim().isNotEmpty) ...[
                                        BayPlatePill(text: plate.trim()),
                                        const SizedBox(width: TorqueTokens.s8),
                                      ],
                                      if (meta.trim().isNotEmpty)
                                        Flexible(
                                          child: Text(
                                            meta.trim(),
                                            style: type.meta.copyWith(
                                              color: TorquePalette.muted,
                                            ),
                                            maxLines: 2,
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: body),
          ?footer,
        ],
      ),
    );
  }
}
