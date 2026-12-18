import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Live sync state for the shell chrome, derived only from providers that
/// exist today. `syncing` comes from pending operations carrying the
/// SYNCING state; there is no separate isSyncing provider.
class ShellSyncStatus {
  const ShellSyncStatus({
    required this.offline,
    required this.syncing,
    required this.queued,
    required this.conflicts,
    this.lowStorage = false,
  });

  final bool offline;
  final bool syncing;
  final int queued;
  final int conflicts;

  /// T-05: local storage sits at/over the pressure watermark. Shown with an
  /// existing label because the l10n universe is frozen (no ARB edit).
  final bool lowStorage;

  bool get isEmpty =>
      !offline && !syncing && queued == 0 && conflicts == 0 && !lowStorage;

  /// Priority-ordered status copy: conflicts outrank syncing, then
  /// offline, then low storage, then the queued count.
  ({String label, Color fg, Color bg, IconData icon, TorquePillTone tone})
  describe(UiStrings t) {
    if (conflicts > 0) {
      return (
        label: t(TechnicianKeys.technicianSyncConflictsCount, <String, Object?>{
          'count': conflicts,
        }),
        fg: TorquePalette.danger,
        bg: TorquePalette.dangerSoft,
        icon: Icons.warning_amber_outlined,
        tone: TorquePillTone.danger,
      );
    }
    if (syncing) {
      return (
        label: t(TechnicianKeys.technicianSyncStateSyncing),
        fg: TorquePalette.warning,
        bg: TorquePalette.warningSoft,
        icon: Icons.sync,
        tone: TorquePillTone.signal,
      );
    }
    if (offline) {
      return (
        label: t(TechnicianKeys.technicianSyncOffline),
        fg: TorquePalette.muted,
        bg: TorquePalette.sunken,
        icon: Icons.cloud_off_outlined,
        tone: TorquePillTone.neutral,
      );
    }
    if (lowStorage) {
      return (
        label: t(TechnicianKeys.technicianDataStorage),
        fg: TorquePalette.warning,
        bg: TorquePalette.warningSoft,
        icon: Icons.sd_storage_outlined,
        tone: TorquePillTone.signal,
      );
    }
    return (
      label: t(TechnicianKeys.technicianSyncPendingCount, <String, Object?>{
        'count': queued,
      }),
      fg: TorquePalette.warning,
      bg: TorquePalette.warningSoft,
      icon: Icons.cloud_upload_outlined,
      tone: TorquePillTone.signal,
    );
  }

  factory ShellSyncStatus.fromRef(WidgetRef ref) {
    final queue = ref.watch(syncQueueStatusProvider).asData?.value;
    final online = ref.watch(connectivityProvider).value ?? true;
    final ops = ref.watch(pendingOperationsProvider).asData?.value;
    final storage = ref.watch(storageUsageProvider).asData?.value;
    return ShellSyncStatus(
      offline: !online,
      syncing: ops?.any((op) => op.state == 'SYNCING') ?? false,
      queued: (queue?.pending ?? 0) + (queue?.failed ?? 0),
      conflicts: queue?.conflicts ?? 0,
      lowStorage: storage?.isLow ?? false,
    );
  }
}

/// Sync status strip above the dock (T1.1): 32 px wash band inside a 44 px
/// hit area; collapses to zero height when there is nothing to say (the
/// shell only mounts it when status is non-empty, so appearing/disappearing
/// is the only layout change and content above is not encroached).
class ShellSyncStatusStrip extends StatelessWidget {
  const ShellSyncStatusStrip({required this.status, super.key});

  final ShellSyncStatus status;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final described = status.describe(t);
    final label = described.label;
    final fg = described.fg;
    final bg = described.bg;
    final icon = described.icon;
    return Semantics(
      key: const Key('shell-sync-status'),
      button: true,
      label: t(TechnicianKeys.technicianSyncTitle),
      child: Material(
        color: TorquePalette.transparent,
        child: InkWell(
          onTap: () => context.push('/sync'),
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                height: 32,
                width: double.infinity,
                color: bg,
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: fg),
                    const SizedBox(width: TorqueTokens.s8),
                    Flexible(
                      child: TorqueLiveCounter(
                        label: label,
                        value: '',
                        child: Text(
                          label,
                          style: type.meta.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sync status pill: conflicts (danger) outrank syncing, then offline,
/// then queued count (signal). Tapping opens the sync screen.
class ShellSyncStatusPill extends StatelessWidget {
  const ShellSyncStatusPill({required this.status, super.key});

  final ShellSyncStatus status;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final described = status.describe(t);
    final label = described.label;
    final tone = described.tone;

    return Semantics(
      key: const Key('shell-sync-status'),
      button: true,
      label: t(TechnicianKeys.technicianSyncTitle),
      child: Material(
        color: TorquePalette.transparent,
        child: InkWell(
          onTap: () => context.push('/sync'),
          borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: TorqueTokens.minTapTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: TorqueTokens.s12),
            alignment: Alignment.center,
            child: TorqueLiveCounter(
              label: label,
              value: '',
              child: TorquePill(label: label, tone: tone, showDot: false),
            ),
          ),
        ),
      ),
    );
  }
}
