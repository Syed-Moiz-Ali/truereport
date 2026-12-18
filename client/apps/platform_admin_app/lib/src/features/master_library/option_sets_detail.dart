import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import '../checklist/checklist_status.dart';
import 'option_sets_disclosure.dart';
import 'option_sets_logic.dart';
import 'option_sets_values.dart';

/// Desktop detail pane of the Inspection Options master-detail.
class OptionSetDetailPane extends ConsumerWidget {
  const OptionSetDetailPane({
    super.key,
    required this.set,
    required this.actions,
    required this.busy,
  });

  final OptionSet set;
  final OptionSetActions actions;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _OptionSetDetailBody(set: set, actions: actions, busy: busy);
}

/// Phone presentation of the same detail body inside a full-height sheet.
class OptionSetValuesSheet extends ConsumerWidget {
  const OptionSetValuesSheet({
    super.key,
    required this.setId,
    required this.fallbackSet,
    required this.actions,
    required this.busy,
    required this.onClose,
  });

  final String setId;
  final OptionSet fallbackSet;
  final OptionSetActions actions;
  final bool busy;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final sets = ref.watch(optionSetsProvider).asData?.value;
    final currentSet =
        sets?.where((s) => s.id == setId).firstOrNull ?? fallbackSet;

    return PtSheet(
      key: const Key('option-set-values-sheet'),
      title: optionSetTitle(
        currentSet,
        Localizations.localeOf(context).languageCode,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _OptionSetDetailBody(
                set: currentSet,
                actions: actions,
                busy: busy,
                padding: EdgeInsets.zero,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: PtButton(
                  key: const Key('option-set-sheet-back'),
                  label: strings(CommonKeys.buttonBack),
                  variant: PtButtonVariant.tonal,
                  onPressed: onClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionSetDetailBody extends ConsumerStatefulWidget {
  const _OptionSetDetailBody({
    required this.set,
    required this.actions,
    required this.busy,
    this.padding = const EdgeInsets.all(20),
  });

  final OptionSet set;
  final OptionSetActions actions;
  final bool busy;
  final EdgeInsetsGeometry padding;

  @override
  ConsumerState<_OptionSetDetailBody> createState() =>
      _OptionSetDetailBodyState();
}

class _OptionSetDetailBodyState extends ConsumerState<_OptionSetDetailBody> {
  bool _detailsOpen = false;

  OptionSet get set => widget.set;

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final languageCode = Localizations.localeOf(context).languageCode;
    final caps = set.capabilities;
    final actions = widget.actions;
    final busy = widget.busy;
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;
    final statusTone = ptToneFromString(
      referenceRecordForStatus(checklistRecords, set.status)?.tone,
    );

    return PtSurface(
      key: Key('option-set-detail-${set.id}'),
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        set.code,
                        style: type.micro.copyWith(
                          color: PtPalette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      optionSetTitle(set, languageCode),
                      style: type.panelTitle,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PtPill(
                label: checklistStatusLabel(ref, set.status),
                tone: statusTone,
              ),
              PtPill(label: '${set.effectiveValuesCount}', showDot: false),
              if (isSystemOptionSet(set))
                PtPill(
                  key: Key('option-set-backend-defined-${set.code}'),
                  label: strings(
                    PlatformAdminKeys.optionSetsBackendDefinedBadge,
                  ),
                  tone: PtTone.info,
                  showDot: false,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PtButton(
                key: const Key('option-set-translations'),
                label: strings(PlatformAdminKeys.pageTranslationReviewTitle),
                variant: PtButtonVariant.tonal,
                onPressed: actions.onTranslations,
              ),
              if (caps.canEdit)
                PtButton(
                  key: const Key('option-set-edit'),
                  label: strings(CommonKeys.buttonEdit),
                  variant: PtButtonVariant.tonal,
                  onPressed: busy ? null : actions.onEdit,
                ),
              if (caps.canAddValue)
                PtButton(
                  key: const Key('option-value-add'),
                  label: strings(PlatformAdminKeys.buttonOptionValueAdd),
                  icon: Icons.add_rounded,
                  variant: PtButtonVariant.tonal,
                  onPressed: busy ? null : actions.onAddValue,
                ),
              if (caps.canDuplicate)
                PtButton(
                  key: const Key('option-set-duplicate'),
                  label: strings(CommonKeys.buttonCopy),
                  icon: Icons.copy_all_outlined,
                  variant: PtButtonVariant.tonal,
                  onPressed: busy ? null : actions.onDuplicate,
                ),
              if (caps.canRetire)
                PtButton(
                  key: const Key('option-set-retire'),
                  label: strings(PlatformAdminKeys.buttonRetire),
                  variant: PtButtonVariant.danger,
                  onPressed: busy ? null : actions.onRetire,
                ),
            ],
          ),
          if (caps.lockedReason == 'BACKEND_DEFINED' ||
              caps.lockedReason == 'CODES_LOCKED') ...[
            const SizedBox(height: 12),
            PtBanner(
              key: const Key('option-set-locked-banner'),
              tone: PtTone.info,
              message: strings(
                PlatformAdminKeys.optionSetsBackendDefinedHelper,
              ),
            ),
          ],
          const SizedBox(height: 14),
          OptionSetDetailsDisclosure(
            open: _detailsOpen,
            onToggle: () => setState(() => _detailsOpen = !_detailsOpen),
            child: OptionSetDetailsBody(set: set),
          ),
          const SizedBox(height: 16),
          _buildValues(context, strings, type),
        ],
      ),
    );
  }

  Widget _buildValues(BuildContext context, UiStrings strings, PtType type) {
    final needsFetch = set.values.isEmpty && set.valuesCount > 0;
    if (needsFetch) {
      return ref
          .watch(optionSetValuesProvider(set.id))
          .when(
            loading: () => const PtSkeleton(height: 180),
            error: (_, _) => PtError(
              message: strings(CommonKeys.stateError),
              retryLabel: strings(CommonKeys.buttonRetry),
              onRetry: () => ref.invalidate(optionSetValuesProvider(set.id)),
            ),
            data: (values) => OptionValuesList(
              set: set,
              values: values,
              actions: widget.actions,
              busy: widget.busy,
            ),
          );
    }
    return OptionValuesList(
      set: set,
      values: set.values,
      actions: widget.actions,
      busy: widget.busy,
    );
  }
}
