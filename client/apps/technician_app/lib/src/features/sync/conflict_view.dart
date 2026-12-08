import 'package:flutter/material.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Presentational Pit Lane conflict detail screen.
class ConflictView extends StatelessWidget {
  const ConflictView({
    required this.title,
    required this.backTooltip,
    required this.onBack,
    required this.loading,
    required this.hasError,
    required this.errorTitle,
    required this.errorBody,
    required this.retryLabel,
    required this.onRetryLoad,
    required this.alreadyResolved,
    required this.alreadyResolvedMessage,
    required this.closeLabel,
    required this.itemTitle,
    required this.subtitle,
    required this.vehicle,
    required this.plate,
    required this.changedLabel,
    required this.workshopTitle,
    required this.yoursTitle,
    required this.fields,
    required this.workshopNote,
    required this.useWorkshopLabel,
    required this.laterLabel,
    required this.onUseWorkshop,
    required this.onLater,
    this.keepMineLabel,
    this.keepMineNote,
    this.onKeepMine,
    this.offline = false,
    this.counterLabel,
    this.resolving = false,
    this.resolveError,
    super.key,
  });

  static const double maxWidth = 960;

  final String title;
  final String? counterLabel;
  final String backTooltip;
  final VoidCallback onBack;

  final bool loading;
  final bool hasError;
  final String errorTitle;
  final String errorBody;
  final String retryLabel;
  final VoidCallback onRetryLoad;

  final bool alreadyResolved;
  final String alreadyResolvedMessage;
  final String closeLabel;

  final String itemTitle;
  final String subtitle;
  final String vehicle;
  final String plate;
  final String changedLabel;

  final String workshopTitle;
  final String yoursTitle;
  final List<HumanConflictField> fields;
  final String workshopNote;

  final String useWorkshopLabel;
  final String? keepMineLabel;
  final String? keepMineNote;
  final String laterLabel;
  final VoidCallback? onUseWorkshop;
  final VoidCallback? onKeepMine;
  final VoidCallback? onLater;
  final bool offline;
  final bool resolving;
  final String? resolveError;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final topBar = PitTopBar(
      title: title,
      subtitle: counterLabel,
      leading: PitIconButton(
        key: const Key('conflict-back'),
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
                          const PitSkeleton(height: 112),
                          SizedBox(height: pit.space.s16),
                          const PitSkeleton(height: 180),
                          SizedBox(height: pit.space.s16),
                          const PitSkeleton(height: 180),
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

    if (hasError) {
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

    if (alreadyResolved) {
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              topBar,
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsetsDirectional.all(pit.space.s24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PitNote(
                            key: const Key('conflict-resolved-note'),
                            tone: PitTone.info,
                            icon: Icons.check_circle_outline,
                            message: alreadyResolvedMessage,
                          ),
                          SizedBox(height: pit.space.s20),
                          PitButton(
                            key: const Key('conflict-close'),
                            label: closeLabel,
                            expand: true,
                            onPressed: onBack,
                          ),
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

    final width = MediaQuery.sizeOf(context).width;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final twoColumns = width >= PitTokens.bpMedium && !highScale;

    final workshopCard = _VersionCard(
      cardKey: const Key('conflict-workshop-card'),
      title: workshopTitle,
      changedLabel: changedLabel,
      fields: fields,
      isWorkshop: true,
    );
    final yoursCard = _VersionCard(
      cardKey: const Key('conflict-yours-card'),
      title: yoursTitle,
      changedLabel: changedLabel,
      fields: fields,
      isWorkshop: false,
    );

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            topBar,
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  pit.space.s16,
                  pit.space.s16,
                  pit.space.s16,
                  pit.space.s16,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PitCard(
                          key: const Key('conflict-hero-card'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      itemTitle,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        height: 28 / 22,
                                        fontWeight: FontWeight.w800,
                                      ).copyWith(color: pit.colors.ink),
                                    ),
                                  ),
                                  SizedBox(width: pit.space.s8),
                                  PitPill(
                                    label: changedLabel,
                                    tone: PitTone.warning,
                                    dense: true,
                                  ),
                                ],
                              ),
                              SizedBox(height: pit.space.s4),
                              Text(
                                subtitle,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 19 / 13,
                                ).copyWith(color: pit.colors.ink2),
                              ),
                              SizedBox(height: pit.space.s12),
                              Wrap(
                                spacing: pit.space.s8,
                                runSpacing: pit.space.s4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      vehicle,
                                      style: pit.type.meta.copyWith(
                                        color: pit.colors.ink,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (plate.isNotEmpty)
                                    PitPlate(plate: plate, dense: true),
                                ],
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: pit.space.s16),
                        if (twoColumns)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: workshopCard),
                              SizedBox(width: pit.space.s16),
                              Expanded(child: yoursCard),
                            ],
                          )
                        else ...[
                          workshopCard,
                          SizedBox(height: pit.space.s12),
                          yoursCard,
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _ConflictBottomBar(
              workshopNote: workshopNote,
              keepMineNote: keepMineNote,
              resolveError: resolveError,
              retryLabel: retryLabel,
              useWorkshopLabel: useWorkshopLabel,
              keepMineLabel: keepMineLabel,
              laterLabel: laterLabel,
              offline: offline,
              resolving: resolving,
              onUseWorkshop: onUseWorkshop,
              onKeepMine: onKeepMine,
              onLater: onLater,
            ),
          ],
        ),
      ),
    );
  }
}

class _ConflictBottomBar extends StatelessWidget {
  const _ConflictBottomBar({
    required this.workshopNote,
    required this.keepMineNote,
    required this.resolveError,
    required this.retryLabel,
    required this.useWorkshopLabel,
    required this.keepMineLabel,
    required this.laterLabel,
    required this.offline,
    required this.resolving,
    required this.onUseWorkshop,
    required this.onKeepMine,
    required this.onLater,
  });

  final String workshopNote;
  final String? keepMineNote;
  final String? resolveError;
  final String retryLabel;
  final String useWorkshopLabel;
  final String? keepMineLabel;
  final String laterLabel;
  final bool offline;
  final bool resolving;
  final VoidCallback? onUseWorkshop;
  final VoidCallback? onKeepMine;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Container(
      key: const Key('conflict-bottom-bar'),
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
            constraints: const BoxConstraints(maxWidth: ConflictView.maxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PitNote(
                  key: const Key('conflict-workshop-note'),
                  tone: PitTone.warning,
                  icon: Icons.info_outline,
                  message: keepMineNote == null
                      ? workshopNote
                      : '$workshopNote $keepMineNote',
                ),
                if (resolveError != null) ...[
                  SizedBox(height: pit.space.s8),
                  PitNote(
                    key: const Key('conflict-error-note'),
                    tone: PitTone.danger,
                    icon: Icons.error_outline,
                    message: resolveError!,
                    action: PitButton(
                      label: retryLabel,
                      variant: PitButtonVariant.tonal,
                      onPressed: resolving ? null : onUseWorkshop,
                    ),
                  ),
                ],
                SizedBox(height: pit.space.s8),
                PitButton(
                  key: const Key('conflict-use-workshop'),
                  label: useWorkshopLabel,
                  expand: true,
                  loading: resolving,
                  onPressed: resolving ? null : onUseWorkshop,
                ),
                if (keepMineLabel != null) ...[
                  SizedBox(height: pit.space.s8),
                  PitButton(
                    key: const Key('conflict-keep-mine'),
                    label: keepMineLabel!,
                    variant: PitButtonVariant.tonal,
                    expand: true,
                    loading: resolving,
                    onPressed: (resolving || offline) ? null : onKeepMine,
                  ),
                ],
                SizedBox(height: pit.space.s4),
                PitButton(
                  key: const Key('conflict-later'),
                  label: laterLabel,
                  variant: PitButtonVariant.text,
                  expand: true,
                  onPressed: resolving ? null : onLater,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionCard extends StatelessWidget {
  const _VersionCard({
    required this.cardKey,
    required this.title,
    required this.changedLabel,
    required this.fields,
    required this.isWorkshop,
  });

  final Key cardKey;
  final String title;
  final String changedLabel;
  final List<HumanConflictField> fields;
  final bool isWorkshop;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return PitCard(
      key: cardKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: pit.type.section),
          SizedBox(height: pit.space.s12),
          for (var i = 0; i < fields.length; i++) ...[
            if (i > 0) ...[
              SizedBox(height: pit.space.s8),
              const PitDivider(),
              SizedBox(height: pit.space.s8),
            ],
            if (highScale)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: pit.space.s8,
                    runSpacing: pit.space.s4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        fields[i].label,
                        style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
                      ),
                      if (fields[i].changed)
                        PitPill(
                          label: changedLabel,
                          tone: PitTone.warning,
                          dense: true,
                        ),
                    ],
                  ),
                  SizedBox(height: pit.space.s4),
                  _FieldValueText(
                    field: fields[i],
                    isWorkshop: isWorkshop,
                    rtl: rtl,
                  ),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          fields[i].label,
                          style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
                        ),
                        if (fields[i].changed) ...[
                          SizedBox(height: pit.space.s4),
                          PitPill(
                            label: changedLabel,
                            tone: PitTone.warning,
                            dense: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: pit.space.s12),
                  Expanded(
                    flex: 6,
                    child: _FieldValueText(
                      field: fields[i],
                      isWorkshop: isWorkshop,
                      rtl: rtl,
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _FieldValueText extends StatelessWidget {
  const _FieldValueText({
    required this.field,
    required this.isWorkshop,
    required this.rtl,
  });

  final HumanConflictField field;
  final bool isWorkshop;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final text = isWorkshop ? field.workshopValue : field.yoursValue;
    final style = pit.type.body.copyWith(
      color: pit.colors.ink,
      fontWeight: field.changed ? FontWeight.w700 : FontWeight.w400,
    );
    if (!field.ltr) {
      return Text(text, style: style);
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(
        text,
        textAlign: rtl ? TextAlign.right : TextAlign.left,
        style: style,
      ),
    );
  }
}
