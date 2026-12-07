import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

enum SummaryBlockerKind { item, conflict, signature }

class SummaryBlockerItem {
  const SummaryBlockerItem({
    required this.kind,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final SummaryBlockerKind kind;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
}

class SummaryWarningItem {
  const SummaryWarningItem({required this.title, this.subtitle});

  final String title;
  final String? subtitle;
}

class SummaryReceiptEntry {
  const SummaryReceiptEntry({
    required this.label,
    required this.value,
    this.ltr = false,
  });

  final String label;
  final String value;
  final bool ltr;
}

/// Presentational Pit Lane summary gate.
class SummaryView extends StatelessWidget {
  const SummaryView({
    required this.title,
    required this.backTooltip,
    required this.onBack,
    required this.loading,
    required this.onRetryLoad,
    required this.retryLabel,
    required this.errorTitle,
    required this.errorBody,
    required this.vehicle,
    required this.plate,
    required this.reference,
    required this.draftScoreLabel,
    required this.score,
    required this.gradeLabel,
    required this.safetyCapApplied,
    required this.safetyCapLabel,
    required this.safetyCapReason,
    required this.itemsAssessed,
    required this.itemsTotal,
    required this.itemsProgressLabel,
    required this.blockersTitle,
    required this.blockers,
    required this.fixLabel,
    required this.warningsTitle,
    required this.warnings,
    required this.conflictsCount,
    required this.conflictMessage,
    required this.readyMessage,
    required this.receiptEntries,
    required this.primaryLabel,
    required this.onPrimary,
    this.completing = false,
    this.readOnly = false,
    this.offlineMessage,
    this.actionError,
    this.hasLoadError = false,
    super.key,
  });

  static const double maxWidth = 760;

  final String title;
  final String backTooltip;
  final VoidCallback onBack;
  final bool loading;
  final bool hasLoadError;
  final VoidCallback onRetryLoad;
  final String retryLabel;
  final String errorTitle;
  final String errorBody;

  final String vehicle;
  final String plate;
  final String reference;

  final String draftScoreLabel;
  final int? score;
  final String gradeLabel;
  final bool safetyCapApplied;
  final String safetyCapLabel;
  final String? safetyCapReason;

  final int itemsAssessed;
  final int itemsTotal;
  final String itemsProgressLabel;

  final String blockersTitle;
  final List<SummaryBlockerItem> blockers;
  final String fixLabel;

  final String warningsTitle;
  final List<SummaryWarningItem> warnings;

  final int conflictsCount;
  final String conflictMessage;

  final String readyMessage;
  final List<SummaryReceiptEntry> receiptEntries;

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool completing;
  final bool readOnly;

  final String? offlineMessage;
  final String? actionError;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final subtitleParts = <String>[
      if (vehicle.trim().isNotEmpty) vehicle.trim(),
      if (plate.trim().isNotEmpty) plate.trim(),
    ];

    final topBar = PitTopBar(
      title: title,
      subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' · '),
      leading: PitIconButton(
        key: const Key('summary-back'),
        icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
        tooltip: backTooltip,
        onPressed: onBack,
      ),
    );

    if (loading) {
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              topBar,
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsetsDirectional.all(pit.space.s16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: maxWidth),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const PitSkeleton(height: 168),
                          SizedBox(height: pit.space.s16),
                          const PitSkeleton(height: 64),
                          SizedBox(height: pit.space.s8),
                          const PitSkeleton(height: 64),
                          SizedBox(height: pit.space.s8),
                          const PitSkeleton(height: 64),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (hasLoadError) {
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              topBar,
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxWidth),
                    child: PitError(
                      title: errorTitle,
                      body: errorBody,
                      retryLabel: retryLabel,
                      onRetry: onRetryLoad,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isReady = blockers.isEmpty && conflictsCount == 0;

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            topBar,
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  pit.space.s16,
                  pit.space.s16,
                  pit.space.s16,
                  pit.space.s24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (offlineMessage != null) ...[
                          PitNote(
                            key: const Key('summary-offline-banner'),
                            tone: PitTone.warning,
                            icon: Icons.cloud_off_outlined,
                            message: offlineMessage!,
                          ),
                          SizedBox(height: pit.space.s12),
                        ],
                        _ScoreHeroCard(
                          draftScoreLabel: draftScoreLabel,
                          score: score,
                          gradeLabel: gradeLabel,
                          safetyCapApplied: safetyCapApplied,
                          safetyCapLabel: safetyCapLabel,
                          safetyCapReason: safetyCapReason,
                          itemsAssessed: itemsAssessed,
                          itemsTotal: itemsTotal,
                          itemsProgressLabel: itemsProgressLabel,
                        ),
                        if (conflictsCount > 0 && !readOnly) ...[
                          SizedBox(height: pit.space.s16),
                          PitNote(
                            key: const Key('summary-conflicts-banner'),
                            tone: PitTone.warning,
                            icon: Icons.sync_problem_outlined,
                            message: conflictMessage,
                          ),
                        ],
                        if (blockers.isNotEmpty) ...[
                          SizedBox(height: pit.space.s20),
                          PitSectionHeader(title: blockersTitle),
                          SizedBox(height: pit.space.s12),
                          PitList(
                            children: [
                              for (var i = 0; i < blockers.length; i++)
                                _BlockerRow(
                                  key: ValueKey<String>('summary-blocker-$i'),
                                  blocker: blockers[i],
                                  fixLabel: fixLabel,
                                  readOnly: readOnly,
                                ),
                            ],
                          ),
                        ],
                        if (warnings.isNotEmpty) ...[
                          SizedBox(height: pit.space.s20),
                          PitSectionHeader(title: warningsTitle),
                          SizedBox(height: pit.space.s12),
                          PitList(
                            children: [
                              for (var i = 0; i < warnings.length; i++)
                                _WarningRow(
                                  key: ValueKey<String>('summary-warning-$i'),
                                  warning: warnings[i],
                                ),
                            ],
                          ),
                        ],
                        if (isReady) ...[
                          SizedBox(height: pit.space.s16),
                          PitNote(
                            key: const Key('summary-ready-note'),
                            tone: PitTone.success,
                            icon: Icons.check_circle_outline,
                            message: readyMessage,
                          ),
                        ],
                        if (receiptEntries.isNotEmpty) ...[
                          SizedBox(height: pit.space.s20),
                          PitList(
                            key: const Key('summary-receipt'),
                            children: [
                              for (final entry in receiptEntries)
                                Padding(
                                  padding: EdgeInsetsDirectional.symmetric(
                                    horizontal: pit.space.s16,
                                    vertical: pit.space.s12,
                                  ),
                                  child: entry.ltr
                                      ? _LtrValueKeyValue(
                                          label: entry.label,
                                          value: entry.value,
                                        )
                                      : PitKeyValue(
                                          label: entry.label,
                                          value: entry.value,
                                        ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _SummaryBottomBar(
              primaryLabel: primaryLabel,
              onPrimary: onPrimary,
              completing: completing,
              actionError: actionError,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreHeroCard extends StatelessWidget {
  const _ScoreHeroCard({
    required this.draftScoreLabel,
    required this.score,
    required this.gradeLabel,
    required this.safetyCapApplied,
    required this.safetyCapLabel,
    required this.safetyCapReason,
    required this.itemsAssessed,
    required this.itemsTotal,
    required this.itemsProgressLabel,
  });

  final String draftScoreLabel;
  final int? score;
  final String gradeLabel;
  final bool safetyCapApplied;
  final String safetyCapLabel;
  final String? safetyCapReason;
  final int itemsAssessed;
  final int itemsTotal;
  final String itemsProgressLabel;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitCard(
      key: const Key('summary-score-hero'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(draftScoreLabel, style: pit.type.eyebrow),
          SizedBox(height: pit.space.s8),
          Wrap(
            spacing: pit.space.s16,
            runSpacing: pit.space.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  score != null ? '$score' : '—',
                  style: const TextStyle(
                    fontSize: 56,
                    height: 64 / 56,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ).copyWith(color: pit.colors.ink),
                ),
              ),
              Text(
                gradeLabel,
                style: const TextStyle(
                  fontSize: 22,
                  height: 28 / 22,
                  fontWeight: FontWeight.w800,
                ).copyWith(color: pit.colors.ink),
              ),
              if (safetyCapApplied)
                PitPill(
                  key: const Key('summary-safety-cap'),
                  label: safetyCapLabel,
                  tone: PitTone.warning,
                  icon: Icons.shield_outlined,
                ),
            ],
          ),
          if (safetyCapApplied &&
              safetyCapReason != null &&
              safetyCapReason!.trim().isNotEmpty) ...[
            SizedBox(height: pit.space.s8),
            Text(
              safetyCapReason!.trim(),
              style: pit.type.meta.copyWith(color: pit.colors.ink2),
            ),
          ],
          SizedBox(height: pit.space.s16),
          Wrap(
            spacing: pit.space.s12,
            runSpacing: pit.space.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PitMiniProgress(
                done: itemsAssessed,
                total: itemsTotal,
                showValue: false,
                semanticLabel: itemsProgressLabel,
              ),
              Text(
                itemsProgressLabel,
                style: pit.type.meta.copyWith(
                  color: pit.colors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BlockerRow extends StatelessWidget {
  const _BlockerRow({
    required this.blocker,
    required this.fixLabel,
    required this.readOnly,
    super.key,
  });

  final SummaryBlockerItem blocker;
  final String fixLabel;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final (dangerFg, _) = pit.tones.pair(PitTone.danger);
    final (warningFg, _) = pit.tones.pair(PitTone.warning);

    final (IconData icon, Color iconColor) = switch (blocker.kind) {
      SummaryBlockerKind.item => (Icons.error_outline, dangerFg),
      SummaryBlockerKind.conflict => (Icons.sync_problem_outlined, warningFg),
      SummaryBlockerKind.signature => (Icons.draw_outlined, warningFg),
    };

    final tappable = !readOnly && blocker.onTap != null;

    return PitRow(
      minHeight: 64,
      leading: Icon(icon, size: pit.space.s20, color: iconColor),
      title: Text(
        blocker.title,
        maxLines: 2,
        style: pit.type.title.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: blocker.subtitle == null || blocker.subtitle!.trim().isEmpty
          ? null
          : Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  blocker.subtitle!,
                  style: pit.type.meta.copyWith(color: pit.colors.ink2),
                ),
              ),
            ),
      trailing: tappable
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  fixLabel,
                  style: pit.type.bodySm.copyWith(
                    color: pit.colors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: pit.space.s4),
                Icon(
                  rtl ? Icons.chevron_left : Icons.chevron_right,
                  size: pit.space.s20,
                  color: pit.colors.ink2,
                ),
              ],
            )
          : null,
      onTap: tappable ? blocker.onTap : null,
    );
  }
}

class _WarningRow extends StatelessWidget {
  const _WarningRow({required this.warning, super.key});

  final SummaryWarningItem warning;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitRow(
      minHeight: 56,
      leading: Icon(Icons.info_outline, size: pit.space.s20, color: pit.colors.ink2),
      title: Text(warning.title, style: pit.type.bodySm),
      subtitle: warning.subtitle == null || warning.subtitle!.trim().isEmpty
          ? null
          : Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  warning.subtitle!,
                  style: pit.type.meta.copyWith(color: pit.colors.ink2),
                ),
              ),
            ),
    );
  }
}

class _LtrValueKeyValue extends StatelessWidget {
  const _LtrValueKeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
          ),
        ),
        SizedBox(width: pit.space.s12),
        Expanded(
          flex: 6,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              textAlign: rtl ? TextAlign.right : TextAlign.left,
              style: pit.type.body.copyWith(color: pit.colors.ink),
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryBottomBar extends StatelessWidget {
  const _SummaryBottomBar({
    required this.primaryLabel,
    required this.onPrimary,
    required this.completing,
    required this.actionError,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool completing;
  final String? actionError;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Container(
      decoration: BoxDecoration(
        color: pit.colors.surface,
        border: Border(top: BorderSide(color: pit.colors.border)),
      ),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: pit.space.s16,
        vertical: pit.space.s8,
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: SummaryView.maxWidth,
              minHeight: PitTokens.bottomBarHeight - 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (actionError != null) ...[
                  PitNote(
                    key: const Key('summary-error-note'),
                    tone: PitTone.danger,
                    icon: Icons.error_outline,
                    message: actionError!,
                  ),
                  SizedBox(height: pit.space.s8),
                ],
                PitButton(
                  key: const Key('summary-primary'),
                  label: primaryLabel,
                  expand: true,
                  loading: completing,
                  onPressed: completing ? null : onPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
