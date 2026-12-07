import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit_controls.dart';
import 'package:technician_app/src/ui/pit_feedback.dart';
import 'package:technician_app/src/ui/pit_surfaces.dart';
import 'package:technician_app/src/ui/pit_theme.dart';
import 'package:technician_app/src/ui/pit_tokens.dart';

enum PitCarTileVariant { live, compact, done }

enum PitItemStatus { pending, current, done, attention, defect, skipped }

class PitCarTile extends StatelessWidget {
  const PitCarTile({
    required this.variant,
    required this.time,
    required this.vehicle,
    required this.plate,
    required this.statusLabel,
    required this.total,
    this.statusTone = PitTone.neutral,
    this.done = 0,
    this.customer,
    this.jobRef,
    this.progressText,
    this.actionLabel,
    this.onTap,
    super.key,
  });

  final PitCarTileVariant variant;
  final String time;
  final String vehicle;
  final String plate;
  final String statusLabel;
  final PitTone statusTone;
  final int done;
  final int total;
  final String? customer;
  final String? jobRef;
  final String? progressText;
  final String? actionLabel;
  final VoidCallback? onTap;

  static const double _compactMinHeight = 148;
  static const double _timeCompactSize = 14;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;

    if (variant == PitCarTileVariant.live) {
      return PitCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                PitLiveMark(label: statusLabel),
                const Spacer(),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(time, style: pit.type.meta),
                ),
              ],
            ),
            SizedBox(height: pit.space.s12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                vehicle,
                maxLines: 3,
                textAlign: TextAlign.start,
                style: pit.type.page,
              ),
            ),
            SizedBox(height: pit.space.s8),
            Wrap(
              spacing: pit.space.s8,
              runSpacing: pit.space.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PitPlate(plate: plate),
                if (customer != null || jobRef != null)
                  Text(
                    [?customer, ?jobRef].join(' · '),
                    style: pit.type.meta,
                  ),
              ],
            ),
            SizedBox(height: pit.space.s16),
            PitMiniProgress(
              done: done,
              total: total,
              semanticLabel: progressText,
            ),
            if (actionLabel != null) ...[
              SizedBox(height: pit.space.s16),
              PitButton(
                label: actionLabel!,
                expand: true,
                onPressed: onTap,
              ),
            ],
          ],
        ),
      );
    }

    if (variant == PitCarTileVariant.done) {
      return PitList(
        children: [
          PitRow(
            minHeight: pit.sizes.listRow,
            leading: Icon(
              Icons.check_circle_outline,
              size: pit.space.s20,
              color: pit.colors.accent,
            ),
            title: Text(vehicle, style: pit.type.bodySm),
            trailing: Icon(
              Icons.chevron_right,
              size: pit.space.s20,
              color: pit.colors.ink2,
            ),
            onTap: onTap,
          ),
        ],
      );
    }

    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return PitPress(
      onTap: onTap,
      semanticLabel: '$vehicle, $plate, $time, $statusLabel',
      radius: pit.radius.card,
      child: Container(
        constraints: const BoxConstraints(minHeight: _compactMinHeight),
        padding: EdgeInsetsDirectional.all(pit.space.s12),
        decoration: BoxDecoration(
          color: pit.colors.surface,
          borderRadius: BorderRadius.circular(pit.radius.card),
          border: Border.all(color: pit.colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (highScale) ...[
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  time,
                  style: pit.type.title.copyWith(
                    fontSize: _timeCompactSize,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(height: pit.space.s4),
              PitStatus(label: statusLabel, tone: statusTone),
            ] else
              Row(
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      time,
                      style: pit.type.title.copyWith(
                        fontSize: _timeCompactSize,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  SizedBox(width: pit.space.s8),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: PitStatus(label: statusLabel, tone: statusTone),
                    ),
                  ),
                ],
              ),
            SizedBox(height: pit.space.s8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                vehicle,
                maxLines: 3,
                textAlign: TextAlign.start,
                style: pit.type.title,
              ),
            ),
            SizedBox(height: pit.space.s8),
            PitPlate(plate: plate, dense: true),
            if (progressText != null) ...[
              SizedBox(height: pit.space.s8),
              Text(progressText!, style: pit.type.meta),
            ],
          ],
        ),
      ),
    );
  }
}

class PitSectionTile extends StatelessWidget {
  const PitSectionTile({
    required this.title,
    required this.done,
    required this.total,
    this.selected = false,
    this.complete = false,
    this.semanticLabel,
    this.onTap,
    super.key,
  });

  final String title;
  final int done;
  final int total;
  final bool selected;
  final bool complete;
  final String? semanticLabel;
  final VoidCallback? onTap;

  static const double _minHeight = 96;
  static const double _barHeight = 5;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final ratio = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    final (successFg, _) = pit.tones.pair(PitTone.success);

    return PitPress(
      onTap: onTap,
      selected: selected,
      semanticLabel: semanticLabel ?? '$title, $done of $total',
      radius: pit.radius.card,
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: EdgeInsetsDirectional.all(pit.space.s12),
        decoration: BoxDecoration(
          color: selected ? pit.colors.accentSubtle : pit.colors.surface,
          borderRadius: BorderRadius.circular(pit.radius.card),
          border: Border.all(
            color: selected ? pit.colors.ink : pit.colors.border,
            width: selected ? PitTokens.focusRingWidth : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: pit.type.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (complete) ...[
                  SizedBox(width: pit.space.s4),
                  Icon(Icons.check_circle, size: pit.space.s16, color: successFg),
                ],
              ],
            ),
            SizedBox(height: pit.space.s8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$done/$total',
                    style: pit.type.meta.copyWith(
                      color: pit.colors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(height: pit.space.s4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(pit.radius.pill),
                  child: Container(
                    height: _barHeight,
                    width: double.infinity,
                    color: pit.colors.surfaceSunken,
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: ratio,
                      child: Container(
                        height: _barHeight,
                        color: complete ? successFg : pit.colors.accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PitItemRow extends StatelessWidget {
  const PitItemRow({
    required this.index,
    required this.title,
    required this.status,
    this.current = false,
    this.safetyCritical = false,
    this.showChevron = true,
    this.statusSemanticLabel,
    this.safetySemanticLabel,
    this.currentBadgeLabel,
    this.onTap,
    super.key,
  });

  final int index;
  final String title;
  final PitItemStatus status;
  final bool current;
  final bool safetyCritical;
  final bool showChevron;
  final String? statusSemanticLabel;
  final String? safetySemanticLabel;
  final String? currentBadgeLabel;
  final VoidCallback? onTap;

  static const double _rowHeight = 64;
  static const double _barWidth = 3;
  static const double _safetyIconSize = 14;
  static const double _nextFontSize = 10.5;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final (successFg, _) = pit.tones.pair(PitTone.success);
    final (warnFg, _) = pit.tones.pair(PitTone.warning);
    final (dangerFg, _) = pit.tones.pair(PitTone.danger);
    final (criticalFg, _) = pit.tones.pair(PitTone.critical);

    final (IconData icon, Color iconColor) = switch (status) {
      PitItemStatus.done => (Icons.check_circle, successFg),
      PitItemStatus.attention => (Icons.warning_amber_rounded, warnFg),
      PitItemStatus.defect => (Icons.cancel_outlined, dangerFg),
      PitItemStatus.skipped => (Icons.block, pit.colors.ink3),
      PitItemStatus.current || PitItemStatus.pending => (
          Icons.radio_button_unchecked,
          pit.colors.borderStrong,
        ),
    };

    final indexText = index.toString().padLeft(2, '0');
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final badgeLabel = currentBadgeLabel ?? 'NEXT';
    final safetyLabel = safetySemanticLabel ?? 'Safety critical';
    final semanticParts = <String>[
      indexText,
      title,
      if (safetyCritical) safetyLabel,
      if (current) badgeLabel,
      ?statusSemanticLabel,
    ];

    return PitPress(
      onTap: onTap,
      selected: current,
      semanticLabel: semanticParts.join(', '),
      radius: 0,
      child: Container(
        constraints: const BoxConstraints(minHeight: _rowHeight),
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: pit.space.s16,
          vertical: pit.space.s12,
        ),
        decoration: BoxDecoration(
          color: current ? pit.colors.accentSubtle : null,
          border: current
              ? BorderDirectional(
                  start: BorderSide(color: pit.colors.accent, width: _barWidth),
                )
              : null,
        ),
        child: Row(
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                indexText,
                style: pit.type.eyebrow.copyWith(color: pit.colors.ink3),
              ),
            ),
            SizedBox(width: pit.space.s12),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: highScale ? 3 : 2,
                      style: pit.type.body.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (safetyCritical) ...[
                    SizedBox(width: pit.space.s8),
                    Semantics(
                      label: safetyLabel,
                      child: Icon(
                        Icons.warning_amber_rounded,
                        size: _safetyIconSize,
                        color: criticalFg,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (current) ...[
              SizedBox(width: pit.space.s8),
              Text(
                badgeLabel,
                style: pit.type.eyebrow.copyWith(
                  fontSize: _nextFontSize,
                  color: pit.colors.accent,
                ),
              ),
            ],
            SizedBox(width: pit.space.s8),
            Icon(icon, size: pit.space.s20, color: iconColor),
            if (showChevron) ...[
              SizedBox(width: pit.space.s8),
              Icon(Icons.chevron_right, size: pit.space.s20, color: pit.colors.ink2),
            ],
          ],
        ),
      ),
    );
  }
}

class PitDecisionSheet extends StatelessWidget {
  const PitDecisionSheet({
    required this.eyebrow,
    required this.title,
    required this.onClose,
    required this.child,
    required this.footer,
    this.scrollController,
    this.heightFactor = _heightFactor,
    this.wrapContent = false,
    this.onScrimTap,
    super.key,
  });

  final String eyebrow;
  final String title;
  final VoidCallback onClose;
  final Widget child;
  final Widget footer;
  final ScrollController? scrollController;
  final double heightFactor;
  final bool wrapContent;
  final VoidCallback? onScrimTap;

  static const double _scrimAlpha = 0.36;
  static const double _heightFactor = 0.90;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final size = MediaQuery.sizeOf(context);
    final centered = size.width >= PitTokens.bpMedium;
    final duration = pit.motion.base(context);

    final sheet = AnimatedContainer(
      duration: duration,
      curve: pit.motion.enter,
      constraints: BoxConstraints(
        maxWidth: PitTokens.widthContent,
        maxHeight: size.height * heightFactor,
      ),
      decoration: BoxDecoration(
        color: pit.colors.surface,
        borderRadius: centered
            ? BorderRadius.circular(pit.radius.sheet)
            : BorderRadius.vertical(top: Radius.circular(pit.radius.sheet)),
        border: Border.all(color: pit.colors.border),
      ),
      child: FocusScope(
        autofocus: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              constraints: BoxConstraints(minHeight: pit.sizes.topBar),
              padding: EdgeInsetsDirectional.fromSTEB(
                pit.space.s20,
                pit.space.s8,
                pit.space.s12,
                pit.space.s4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: PitTokens.sheetGrabberWidth,
                      height: PitTokens.sheetGrabberHeight,
                      decoration: BoxDecoration(
                        color: pit.colors.borderStrong,
                        borderRadius: BorderRadius.circular(pit.radius.pill),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: Text(eyebrow, style: pit.type.eyebrow)),
                      PitIconButton(
                        icon: Icons.close,
                        tooltip: 'Close',
                        onPressed: onClose,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const PitDivider(),
            if (wrapContent)
              Flexible(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: EdgeInsetsDirectional.fromSTEB(
                    pit.space.s20,
                    pit.space.s16,
                    pit.space.s20,
                    pit.space.s20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: pit.type.page),
                      SizedBox(height: pit.space.s8),
                      child,
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: EdgeInsetsDirectional.fromSTEB(
                    pit.space.s20,
                    pit.space.s16,
                    pit.space.s20,
                    pit.sizes.bottomBar + pit.space.s16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: pit.type.page),
                      SizedBox(height: pit.space.s8),
                      child,
                    ],
                  ),
                ),
              ),
            Container(
              width: double.infinity,
              padding: EdgeInsetsDirectional.all(pit.space.s16),
              decoration: BoxDecoration(
                color: pit.colors.surface,
                border: Border(top: BorderSide(color: pit.colors.border)),
                borderRadius: centered
                    ? BorderRadius.vertical(bottom: Radius.circular(pit.radius.sheet))
                    : null,
              ),
              child: footer,
            ),
          ],
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onScrimTap ?? onClose,
      child: ColoredBox(
        color: pit.colors.ink.withValues(alpha: _scrimAlpha),
        child: Align(
          alignment: centered ? Alignment.center : Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {},
            child: sheet,
          ),
        ),
      ),
    );
  }
}
