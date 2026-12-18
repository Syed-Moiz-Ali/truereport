import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../checklist/checklist_status.dart';
import '../localization/inline_translation_models.dart';
import '../localization/inline_translation_tabs.dart';
import '../localization/translation_issue_dialog.dart';
import 'item_bands_section.dart';
import 'item_evidence_section.dart';
import 'item_fields_section.dart';
import 'item_parameter_pickers.dart';
import 'master_item_error_messages.dart';

/// Supported `?step=` slugs for [ItemEditPage].
enum ItemEditStep {
  basics('basics'),
  content('content'),
  evidence('evidence'),
  fields('fields'),
  bands('bands'),
  review('review');

  const ItemEditStep(this.slug);
  final String slug;

  static ItemEditStep fromSlug(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final step in ItemEditStep.values) {
      if (step.slug == normalized) return step;
    }
    return ItemEditStep.basics;
  }
}

/// Master checklist item editor (`/checklist/items/:id/edit`) rebuilt in the
/// Control Room language inside [PtShell].
class ItemEditPage extends ConsumerStatefulWidget {
  const ItemEditPage({super.key, required this.itemId, this.stepSlug});

  final String itemId;
  final String? stepSlug;

  @override
  ConsumerState<ItemEditPage> createState() => _ItemEditPageState();
}

class _ItemEditPageState extends ConsumerState<ItemEditPage> {
  late ItemEditStep _step;
  String? _selectedVersionId;
  bool _creatingDraft = false;
  bool _publishing = false;
  bool _retiring = false;
  bool _duplicating = false;
  bool _savingStep = false;

  final _basicsKey = GlobalKey<_BasicsSectionState>();
  final _contentKey = GlobalKey<_SourceContentSectionState>();
  final _evidenceKey = GlobalKey<EvidenceRulesSectionState>();
  final _issueFieldsKey = GlobalKey<IssueFieldsSectionState>();
  final _bandsKey = GlobalKey<MeasurementBandsSectionState>();

  @override
  void initState() {
    super.initState();
    _step = ItemEditStep.fromSlug(widget.stepSlug);
  }

  @override
  void didUpdateWidget(covariant ItemEditPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId != widget.itemId) {
      _selectedVersionId = null;
      _step = ItemEditStep.fromSlug(widget.stepSlug);
    } else if (oldWidget.stepSlug != widget.stepSlug &&
        widget.stepSlug != null) {
      final parsed = ItemEditStep.fromSlug(widget.stepSlug);
      if (parsed != _step) _step = parsed;
    }
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _selectStep(ItemEditStep next) {
    if (next == _step) return;
    setState(() => _step = next);
    try {
      context.replace(
        '/checklist/items/${widget.itemId}/edit?step=${next.slug}',
      );
    } catch (_) {}
  }

  void _showToast(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: isError ? PtPalette.danger : PtPalette.accent,
        content: Text(
          message,
          style: context.ptType.body.copyWith(color: PtPalette.onAccent),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _saveCurrentStep() async {
    if (_savingStep) return;
    setState(() => _savingStep = true);
    try {
      switch (_step) {
        case ItemEditStep.basics:
          await _basicsKey.currentState?.save();
        case ItemEditStep.content:
          await _contentKey.currentState?.save();
        case ItemEditStep.evidence:
          await _evidenceKey.currentState?.save();
        case ItemEditStep.fields:
          await _issueFieldsKey.currentState?.save();
        case ItemEditStep.bands:
          await _bandsKey.currentState?.save();
        case ItemEditStep.review:
          break;
      }
    } finally {
      if (mounted) setState(() => _savingStep = false);
    }
  }

  Future<void> _createDraft() async {
    if (_creatingDraft) return;
    setState(() => _creatingDraft = true);
    try {
      await ref.read(platformConfigActionsProvider).createDraft(widget.itemId);
      if (!mounted) return;
      setState(() => _selectedVersionId = null);
      ref.invalidate(itemDetailProvider(widget.itemId));
    } catch (error) {
      if (!mounted) return;
      _showToast(
        itemCreateFailureMessage(ref.read(uiStringsProvider), error),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _creatingDraft = false);
    }
  }

  Future<void> _publish(PlatformItemVersion draft) async {
    if (_publishing) return;
    final strings = ref.read(uiStringsProvider);
    final confirmed = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => PtSheet(
        title: strings(PlatformAdminKeys.buttonItemPublish),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${strings(PlatformAdminKeys.buttonItemPublish)} · v${draft.versionNo}',
              style: context.ptType.body,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.tonal,
                  onPressed: () => Navigator.of(sheetContext).pop(false),
                ),
                const SizedBox(width: 10),
                PtButton(
                  key: const Key('item-edit-publish-confirm'),
                  label: strings(PlatformAdminKeys.buttonItemPublish),
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _publishing = true);
    try {
      await ref
          .read(platformConfigActionsProvider)
          .publishItem(widget.itemId, draft.id);
      if (!mounted) return;
      _showToast(strings(PlatformAdminKeys.toastItemPublished));
      setState(() => _selectedVersionId = null);
      ref.invalidate(itemDetailProvider(widget.itemId));
    } catch (error) {
      if (!mounted) return;
      if (error is AppFailure && error.code == 'TRANSLATION_REVIEW_REQUIRED') {
        await showTranslationIssuesDialog(context, error);
        return;
      }
      _showToast(itemCreateFailureMessage(strings, error), isError: true);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _duplicate(PlatformItem item) async {
    if (_duplicating) return;
    setState(() => _duplicating = true);
    final strings = ref.read(uiStringsProvider);
    try {
      final detail = await ref
          .read(platformConfigActionsProvider)
          .duplicateItem(item.id);
      if (!mounted) return;
      _showToast(strings(PlatformAdminKeys.toastItemCreated));
      _navigate('/checklist/items/${detail.item.id}/edit');
    } catch (error) {
      if (!mounted) return;
      _showToast(itemCreateFailureMessage(strings, error), isError: true);
    } finally {
      if (mounted) setState(() => _duplicating = false);
    }
  }

  Future<void> _retire(PlatformItem item) async {
    if (_retiring) return;
    final strings = ref.read(uiStringsProvider);
    final confirmed = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => PtSheet(
        title: strings(PlatformAdminKeys.buttonItemRetire),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings(PlatformAdminKeys.dialogRetireConfirm),
              style: context.ptType.body,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.tonal,
                  onPressed: () => Navigator.of(sheetContext).pop(false),
                ),
                const SizedBox(width: 10),
                PtButton(
                  key: const Key('item-edit-retire-confirm'),
                  label: strings(PlatformAdminKeys.buttonRetire),
                  variant: PtButtonVariant.danger,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _retiring = true);
    try {
      await ref.read(platformConfigActionsProvider).retireItem(item.id);
      if (!mounted) return;
      _showToast(strings(PlatformAdminKeys.toastItemRetired));
      _navigate('/checklist/items');
    } catch (error) {
      if (!mounted) return;
      _showToast(itemCreateFailureMessage(strings, error), isError: true);
    } finally {
      if (mounted) setState(() => _retiring = false);
    }
  }

  String _stepLabel(UiStrings strings, ItemEditStep step) => switch (step) {
    ItemEditStep.basics => strings(PlatformAdminKeys.stepItemBasics),
    ItemEditStep.content => strings(PlatformAdminKeys.stepItemContent),
    ItemEditStep.evidence => strings(PlatformAdminKeys.stepItemEvidence),
    ItemEditStep.fields => strings(PlatformAdminKeys.stepItemIssueOptions),
    ItemEditStep.bands => strings(PlatformAdminKeys.stepItemMeasurements),
    ItemEditStep.review => strings(PlatformAdminKeys.stepItemReview),
  };

  bool _canPublishDraft(PlatformItemDetail detail, PlatformItemVersion? draft) {
    if (draft == null || draft.status != 'DRAFT') return false;
    return draft.label.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final detailAsync = ref.watch(itemDetailProvider(widget.itemId));
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;

    return detailAsync.when(
      loading: () => Padding(
        padding: context.ptGutterInsets.add(
          const EdgeInsets.symmetric(vertical: 24),
        ),
        child: const PtSkeleton(height: 360),
      ),
      error: (error, _) {
        final isNotFound = error is AppFailure && error.statusCode == 404;
        return Padding(
          padding: context.ptGutterInsets.add(
            const EdgeInsets.symmetric(vertical: 24),
          ),
          child: isNotFound
              ? PtEmpty(
                  key: const Key('item-edit-not-found'),
                  icon: Icons.search_off_rounded,
                  title: strings(CommonKeys.emptyTitle),
                  message: strings(CommonKeys.errorGeneric),
                  action: PtButton(
                    label: strings(CommonKeys.buttonBack),
                    variant: PtButtonVariant.tonal,
                    onPressed: () => _navigate('/checklist/items'),
                  ),
                )
              : PtError(
                  message: itemCreateFailureMessage(strings, error),
                  retryLabel: strings(CommonKeys.buttonRetry),
                  onRetry: () =>
                      ref.invalidate(itemDetailProvider(widget.itemId)),
                ),
        );
      },
      data: (detail) {
        final versions = detail.versions;
        final fallback = detail.draftVersion ?? detail.publishedVersion;
        final selectedId =
            _selectedVersionId != null &&
                versions.any((v) => v.id == _selectedVersionId)
            ? _selectedVersionId
            : fallback?.id;
        final version = selectedId == null
            ? null
            : versions.firstWhere((v) => v.id == selectedId);
        final editable = version != null && version.status == 'DRAFT';
        final draft = detail.draftVersion;
        final canPublish = _canPublishDraft(detail, draft);

        Widget? primaryAction;
        if (_step == ItemEditStep.review && draft != null) {
          primaryAction = PtButton(
            key: const Key('item-edit-primary'),
            label: strings(PlatformAdminKeys.buttonItemPublish),
            busy: _publishing,
            onPressed: canPublish && !_publishing
                ? () => _publish(draft)
                : null,
          );
        } else if (editable && _step != ItemEditStep.review) {
          primaryAction = PtButton(
            key: const Key('item-edit-primary'),
            label: strings(PlatformAdminKeys.buttonItemSaveDraft),
            busy: _savingStep,
            onPressed: _savingStep ? null : _saveCurrentStep,
          );
        }

        Widget? floatingAction;
        if (!isDesktop) {
          if (_step == ItemEditStep.review && draft != null) {
            floatingAction = PtFloatingAction(
              key: const Key('item-edit-primary'),
              label: strings(PlatformAdminKeys.buttonItemPublish),
              icon: Icons.publish_rounded,
              loading: _publishing,
              onPressed: canPublish && !_publishing
                  ? () => _publish(draft)
                  : null,
            );
          } else if (_step == ItemEditStep.fields && editable) {
            floatingAction = PtFloatingAction(
              key: const Key('issue-fields-add'),
              label: strings(PlatformAdminKeys.buttonItemAdd),
              icon: Icons.add_rounded,
              onPressed: () => _issueFieldsKey.currentState?.addField(),
            );
          } else if (_step == ItemEditStep.bands && editable) {
            floatingAction = PtFloatingAction(
              key: const Key('measurement-bands-add'),
              label: strings(PlatformAdminKeys.buttonMeasureBandAdd),
              icon: Icons.add_rounded,
              onPressed: () => _bandsKey.currentState?.addBand(),
            );
          } else if (editable && _step != ItemEditStep.review) {
            floatingAction = PtFloatingAction(
              key: const Key('item-edit-primary'),
              label: strings(PlatformAdminKeys.buttonItemSaveDraft),
              icon: Icons.save_outlined,
              loading: _savingStep,
              onPressed: _savingStep ? null : _saveCurrentStep,
            );
          }
        }

        return PtPageFrame(
          floatingAction: floatingAction,
          child: SingleChildScrollView(
            padding: context.ptGutterInsets.add(
              EdgeInsets.only(top: 24, bottom: isDesktop ? 32 : 180),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(
                  context,
                  strings,
                  detail,
                  version,
                  isDesktop: isDesktop,
                  primaryAction: isDesktop ? primaryAction : null,
                ),
                const SizedBox(height: 16),
                if (version == null)
                  PtEmpty(
                    key: const Key('item-edit-no-draft'),
                    icon: Icons.note_add_outlined,
                    title: strings(CommonKeys.emptyTitle),
                    message: strings(PlatformAdminKeys.alertVersionImmutable),
                    action: PtButton(
                      label: strings(CommonKeys.buttonCreateDraft),
                      busy: _creatingDraft,
                      onPressed: _creatingDraft ? null : _createDraft,
                    ),
                  )
                else ...[
                  if (!editable) ...[
                    PtBanner(
                      key: const Key('item-edit-immutable-banner'),
                      tone: PtTone.warning,
                      message: strings(PlatformAdminKeys.alertVersionImmutable),
                      action: detail.draftVersion == null
                          ? PtButton(
                              key: const Key(
                                'item-edit-immutable-create-draft',
                              ),
                              label: strings(CommonKeys.buttonCreateDraft),
                              variant: PtButtonVariant.tonal,
                              busy: _creatingDraft,
                              onPressed: _creatingDraft ? null : _createDraft,
                            )
                          : null,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (isDesktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 220, child: _buildStepRail(strings)),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _buildStepBody(
                            strings,
                            detail,
                            version,
                            editable,
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _buildPhoneSteps(strings),
                    const SizedBox(height: 16),
                    _buildStepBody(strings, detail, version, editable),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    UiStrings strings,
    PlatformItemDetail detail,
    PlatformItemVersion? version, {
    required bool isDesktop,
    required Widget? primaryAction,
  }) {
    final type = context.ptType;
    final item = detail.item;
    final published = detail.publishedVersion;
    final canViewLive = published != null && version?.id != published.id;
    final canCreateDraft = detail.draftVersion == null;
    final canRetire = item.status != 'RETIRED';

    final overflowMenu = PopupMenuButton<String>(
      key: const Key('item-edit-overflow'),
      icon: const Icon(Icons.more_vert_rounded),
      tooltip: strings(PlatformAdminKeys.buttonTemplateDuplicate),
      onSelected: (choice) {
        switch (choice) {
          case 'draft':
            _createDraft();
          case 'live':
            if (published != null) {
              setState(() => _selectedVersionId = published.id);
            }
          case 'duplicate':
            _duplicate(item);
          case 'retire':
            _retire(item);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          key: const Key('item-edit-duplicate'),
          value: 'duplicate',
          enabled: !_duplicating,
          child: Text(strings(PlatformAdminKeys.buttonTemplateDuplicate)),
        ),
        if (canCreateDraft)
          PopupMenuItem<String>(
            value: 'draft',
            enabled: !_creatingDraft,
            child: Text(strings(CommonKeys.buttonCreateDraft)),
          ),
        if (canViewLive)
          PopupMenuItem<String>(
            value: 'live',
            child: Text(
              '${strings(PlatformAdminKeys.statusPublished)} · v${published.versionNo}',
            ),
          ),
        if (canRetire)
          PopupMenuItem<String>(
            value: 'retire',
            enabled: !_retiring,
            child: Text(
              strings(PlatformAdminKeys.buttonItemRetire),
              style: type.body.copyWith(color: PtPalette.danger),
            ),
          ),
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PtIconButton(
          key: const Key('item-edit-back'),
          icon: Icons.arrow_back_rounded,
          semanticLabel: strings(CommonKeys.buttonBack),
          onPressed: () => _navigate('/checklist/items'),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.label.isEmpty ? item.code : item.label,
                style: type.display,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      item.code,
                      style: type.meta.copyWith(
                        color: PtPalette.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  PtPill(
                    key: const Key('item-edit-status-pill'),
                    label: checklistStatusLabel(ref, item.status),
                    tone: ptToneFromString(
                      referenceRecordForStatus(
                        ref.watch(statusesProvider('checklist')).value,
                        item.status,
                      )?.tone,
                    ),
                  ),
                  if (version != null)
                    PtPill(
                      key: const Key('item-edit-version-pill'),
                      label:
                          'v${version.versionNo} · ${checklistStatusLabel(ref, version.status)}',
                      tone: ptToneFromString(
                        referenceRecordForStatus(
                          ref.watch(statusesProvider('checklist')).value,
                          version.status,
                        )?.tone,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        overflowMenu,
        if (isDesktop && primaryAction != null) ...[
          const SizedBox(width: 8),
          primaryAction,
        ],
      ],
    );
  }

  Widget _buildStepRail(UiStrings strings) {
    final type = context.ptType;
    return PtSurface(
      key: const Key('item-edit-step-rail'),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final step in ItemEditStep.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Material(
                color: step == _step
                    ? PtPalette.accentSoft
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(PtShape.control),
                child: InkWell(
                  key: Key('item-edit-step-${step.slug}'),
                  borderRadius: BorderRadius.circular(PtShape.control),
                  onTap: () => _selectStep(step),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Text(
                      _stepLabel(strings, step),
                      style: type.body.copyWith(
                        color: step == _step ? PtPalette.accent : PtPalette.ink,
                        fontWeight: step == _step
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPhoneSteps(UiStrings strings) {
    return PtSegmented<ItemEditStep>(
      key: const Key('item-edit-step-segmented'),
      scrollable: true,
      values: ItemEditStep.values,
      selected: _step,
      labelOf: (step) => _stepLabel(strings, step),
      onChanged: _selectStep,
    );
  }

  Widget _buildStepBody(
    UiStrings strings,
    PlatformItemDetail detail,
    PlatformItemVersion version,
    bool editable,
  ) {
    final key = ItemVersionKey(widget.itemId, version.id);
    final configAsync = ref.watch(itemConfigProvider(key));
    final optionSets =
        (ref.watch(optionSetsProvider).asData?.value ?? const <OptionSet>[])
            .where((set) => set.isChecklistCatalog)
            .toList(growable: false);

    switch (_step) {
      case ItemEditStep.basics:
        return configAsync.when(
          loading: () => const PtSkeleton(height: 280),
          error: (error, _) => PtError(
            message: itemCreateFailureMessage(strings, error),
            retryLabel: strings(CommonKeys.buttonRetry),
            onRetry: () => ref.invalidate(itemConfigProvider(key)),
          ),
          data: (config) => _BasicsSection(
            key: _basicsKey,
            item: detail.item,
            metadata: config.metadata,
            bands: config.measurementBands,
            editable: editable,
            onSave: (metadata) => ref
                .read(platformConfigActionsProvider)
                .saveMetadata(widget.itemId, metadata),
          ),
        );
      case ItemEditStep.content:
        final config = configAsync.asData?.value;
        return InlineTranslationTabs(
          key: const Key('item-edit-translation-tabs'),
          entityType: 'ITEM',
          entityId: version.id,
          initialTranslations: version.fieldTranslations,
          fields: [
            TranslationFieldSpec(
              field: 'label',
              label: strings(PlatformAdminKeys.reviewFieldLabel),
              sourceText: version.label,
            ),
            TranslationFieldSpec(
              field: 'instruction',
              label: strings(PlatformAdminKeys.reviewFieldInstruction),
              sourceText: version.instruction,
              multiline: true,
            ),
            TranslationFieldSpec(
              field: 'standardSpec',
              label: strings(PlatformAdminKeys.fieldItemStandardSpecEn),
              sourceText: config?.metadata.standardSpec ?? version.standardSpec,
              multiline: true,
            ),
          ],
          onChanged: () {
            ref.invalidate(itemDetailProvider(widget.itemId));
            ref.invalidate(itemConfigProvider(key));
          },
          sourceContent: _SourceContentSection(
            key: _contentKey,
            label: version.label,
            instruction: version.instruction,
            editable: editable,
            onSave: (label, instruction) => ref
                .read(platformConfigActionsProvider)
                .saveSourceContent(
                  widget.itemId,
                  version.id,
                  label: label,
                  instruction: instruction,
                ),
          ),
        );
      case ItemEditStep.evidence:
        return configAsync.when(
          loading: () => const PtSkeleton(height: 280),
          error: (error, _) => PtError(
            message: itemCreateFailureMessage(strings, error),
            retryLabel: strings(CommonKeys.buttonRetry),
            onRetry: () => ref.invalidate(itemConfigProvider(key)),
          ),
          data: (config) => EvidenceRulesSection(
            key: _evidenceKey,
            resultOptions: version.resultOptions,
            rules: config.evidenceRules,
            editable: editable,
            onSave: (rules) => ref
                .read(platformConfigActionsProvider)
                .saveConfig(
                  itemId: widget.itemId,
                  versionId: version.id,
                  evidenceRules: rules,
                ),
          ),
        );
      case ItemEditStep.fields:
        return configAsync.when(
          loading: () => const PtSkeleton(height: 280),
          error: (error, _) => PtError(
            message: itemCreateFailureMessage(strings, error),
            retryLabel: strings(CommonKeys.buttonRetry),
            onRetry: () => ref.invalidate(itemConfigProvider(key)),
          ),
          data: (config) => IssueFieldsSection(
            key: _issueFieldsKey,
            fields: config.issueFields,
            optionSets: optionSets,
            resultOptions: version.resultOptions,
            editable: editable,
            onSave: (fields) => ref
                .read(platformConfigActionsProvider)
                .saveConfig(
                  itemId: widget.itemId,
                  versionId: version.id,
                  issueFields: fields,
                ),
          ),
        );
      case ItemEditStep.bands:
        return configAsync.when(
          loading: () => const PtSkeleton(height: 280),
          error: (error, _) => PtError(
            message: itemCreateFailureMessage(strings, error),
            retryLabel: strings(CommonKeys.buttonRetry),
            onRetry: () => ref.invalidate(itemConfigProvider(key)),
          ),
          data: (config) => MeasurementBandsSection(
            key: _bandsKey,
            bands: config.measurementBands,
            issueFields: config.issueFields,
            defaultUnit: config.metadata.measurementUnit,
            editable: editable,
            onSave: (bands) async {
              final actions = ref.read(platformConfigActionsProvider);
              await actions.saveConfig(
                itemId: widget.itemId,
                versionId: version.id,
                measurementBands: bands,
              );
              final derived = deriveStandardSpec(bands);
              if (derived != config.metadata.standardSpec) {
                await actions.saveMetadata(
                  widget.itemId,
                  ItemMetadata(
                    itemId: widget.itemId,
                    measurementUnit: config.metadata.measurementUnit,
                    sensorTool: config.metadata.sensorTool,
                    standardSpec: derived,
                    safetyCritical: config.metadata.safetyCritical,
                    multiPoint: config.metadata.multiPoint,
                    maxTyreAgeYears: config.metadata.maxTyreAgeYears,
                    allowFreeTextNote: false,
                    sortOrder: config.metadata.sortOrder,
                    guideImageId: '',
                  ),
                );
              }
            },
          ),
        );
      case ItemEditStep.review:
        return _buildReviewStep(strings, detail);
    }
  }

  bool _hasTranslations(PlatformItemVersion draft) {
    final hasNonEnLocale = draft.translations.entries.any(
      (e) => e.key != 'en' && e.value.label.trim().isNotEmpty,
    );
    if (hasNonEnLocale) return true;
    final labelByLang = draft.fieldTranslations['label'];
    if (labelByLang != null &&
        labelByLang.entries.any(
          (e) => e.key != 'en' && e.value.trim().isNotEmpty,
        )) {
      return true;
    }
    return false;
  }

  Widget _buildReviewStep(UiStrings strings, PlatformItemDetail detail) {
    final draft = detail.draftVersion;
    if (draft == null) {
      return PtEmpty(
        key: const Key('item-edit-review-no-draft'),
        icon: Icons.note_add_outlined,
        title: strings(CommonKeys.emptyTitle),
        message: strings(PlatformAdminKeys.alertVersionImmutable),
        action: PtButton(
          label: strings(CommonKeys.buttonCreateDraft),
          busy: _creatingDraft,
          onPressed: _creatingDraft ? null : _createDraft,
        ),
      );
    }

    final key = ItemVersionKey(widget.itemId, draft.id);
    final configAsync = ref.watch(itemConfigProvider(key));
    final type = context.ptType;

    return configAsync.when(
      loading: () => const PtSkeleton(height: 240),
      error: (error, _) => PtError(
        message: itemCreateFailureMessage(strings, error),
        retryLabel: strings(CommonKeys.buttonRetry),
        onRetry: () => ref.invalidate(itemConfigProvider(key)),
      ),
      data: (config) {
        final derivedStandard = deriveStandardSpec(config.measurementBands);
        final standardDisplay = derivedStandard.isNotEmpty
            ? derivedStandard
            : (config.metadata.standardSpec.trim().isNotEmpty
                  ? config.metadata.standardSpec.trim()
                  : '—');
        final needsTranslation = !_hasTranslations(draft);
        final readyToPublish =
            !needsTranslation && _canPublishDraft(detail, draft);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PtSurface(
              key: const Key('item-edit-review-card'),
              header: Text(
                strings(PlatformAdminKeys.stepItemReview),
                style: type.panelTitle,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReviewFact(
                    key: const Key('item-edit-review-standard'),
                    label: strings(PlatformAdminKeys.fieldItemStandardSpecEn),
                    value: standardDisplay,
                  ),
                  const Divider(height: 16),
                  _ReviewFact(
                    label: strings(PlatformAdminKeys.sectionItemIssueFields),
                    value: '${config.issueFields.length}',
                  ),
                  const Divider(height: 16),
                  _ReviewFact(
                    label: strings(PlatformAdminKeys.sectionItemEvidenceRules),
                    value: '${config.evidenceRules.length}',
                  ),
                  const Divider(height: 16),
                  _ReviewFact(
                    label: strings(
                      PlatformAdminKeys.sectionItemMeasurementBands,
                    ),
                    value: '${config.measurementBands.length}',
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings(PlatformAdminKeys.pageTranslationReviewTitle),
                          style: type.meta,
                        ),
                      ),
                      PtPill(
                        key: const Key('item-edit-review-translations-status'),
                        label: needsTranslation
                            ? strings(PlatformAdminKeys.textNeedsTranslation)
                            : strings(
                                PlatformAdminKeys
                                    .checklistTemplatesReadinessReady,
                              ),
                        tone: needsTranslation
                            ? PtTone.warning
                            : PtTone.success,
                        showDot: false,
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings(PlatformAdminKeys.buttonItemPublish),
                          style: type.meta,
                        ),
                      ),
                      PtPill(
                        key: const Key('item-edit-review-readiness'),
                        label: needsTranslation
                            ? strings(PlatformAdminKeys.textNeedsTranslation)
                            : (readyToPublish
                                  ? strings(
                                      PlatformAdminKeys
                                          .checklistTemplatesReadinessReady,
                                    )
                                  : strings(
                                      PlatformAdminKeys
                                          .checklistBuilderPublishBlockedTitle,
                                    )),
                        tone: readyToPublish ? PtTone.success : PtTone.warning,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.end,
              children: [
                PtButton(
                  key: const Key('item-edit-review-translations'),
                  label: strings(
                    PlatformAdminKeys.pageTranslationReviewBlockedOpen,
                  ),
                  variant: PtButtonVariant.tonal,
                  onPressed: () =>
                      _navigate('/configuration/translations?scope=ITEM'),
                ),
                if (detail.item.status != 'RETIRED')
                  PtButton(
                    key: const Key('item-edit-retire'),
                    label: strings(PlatformAdminKeys.buttonItemRetire),
                    variant: PtButtonVariant.danger,
                    busy: _retiring,
                    onPressed: _retiring ? null : () => _retire(detail.item),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _ReviewFact extends StatelessWidget {
  const _ReviewFact({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Row(
      children: [
        Expanded(child: Text(label, style: type.meta)),
        const SizedBox(width: 12),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            value,
            style: type.body.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _BasicsSection extends ConsumerStatefulWidget {
  const _BasicsSection({
    super.key,
    required this.item,
    required this.metadata,
    required this.bands,
    required this.editable,
    required this.onSave,
  });

  final PlatformItem item;
  final ItemMetadata metadata;
  final List<MeasurementBand> bands;
  final bool editable;
  final Future<void> Function(ItemMetadata metadata) onSave;

  @override
  ConsumerState<_BasicsSection> createState() => _BasicsSectionState();
}

class _BasicsSectionState extends ConsumerState<_BasicsSection> {
  late final TextEditingController _maxTyreAge;
  late final TextEditingController _sortOrder;
  final _maxTyreAgeFocus = FocusNode();
  final _sortOrderFocus = FocusNode();
  late String _measurementUnit;
  late String _sensorTool;
  late bool _safetyCritical;
  late bool _multiPoint;
  String? _maxTyreAgeError;
  String? _sortOrderError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _measurementUnit = widget.metadata.measurementUnit;
    _sensorTool = widget.metadata.sensorTool;
    _maxTyreAge = TextEditingController(
      text: widget.metadata.maxTyreAgeYears?.toString() ?? '',
    );
    _sortOrder = TextEditingController(
      text: widget.metadata.sortOrder.toString(),
    );
    _safetyCritical = widget.metadata.safetyCritical;
    _multiPoint = widget.metadata.multiPoint;
  }

  @override
  void didUpdateWidget(covariant _BasicsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.metadata, widget.metadata)) {
      _measurementUnit = widget.metadata.measurementUnit;
      _sensorTool = widget.metadata.sensorTool;
      _maxTyreAge.text = widget.metadata.maxTyreAgeYears?.toString() ?? '';
      _sortOrder.text = widget.metadata.sortOrder.toString();
      _safetyCritical = widget.metadata.safetyCritical;
      _multiPoint = widget.metadata.multiPoint;
    }
  }

  @override
  void dispose() {
    _maxTyreAge.dispose();
    _sortOrder.dispose();
    _maxTyreAgeFocus.dispose();
    _sortOrderFocus.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (_saving || !widget.editable) return;
    final strings = ref.read(uiStringsProvider);
    final rawTyre = _maxTyreAge.text.trim();
    final parsedTyre = rawTyre.isEmpty ? null : int.tryParse(rawTyre);
    final rawOrder = _sortOrder.text.trim();
    final parsedOrder = rawOrder.isEmpty ? 0 : int.tryParse(rawOrder);

    final tyreError =
        (rawTyre.isNotEmpty && (parsedTyre == null || parsedTyre < 0))
        ? strings(CommonKeys.validationRequired)
        : null;
    final orderError = (rawOrder.isNotEmpty && parsedOrder == null)
        ? strings(CommonKeys.validationRequired)
        : null;

    setState(() {
      _maxTyreAgeError = tyreError;
      _sortOrderError = orderError;
    });
    if (tyreError != null) {
      _maxTyreAgeFocus.requestFocus();
      return;
    }
    if (orderError != null) {
      _sortOrderFocus.requestFocus();
      return;
    }

    setState(() => _saving = true);
    final derived = deriveStandardSpec(widget.bands);
    final effectiveStandard = derived.isNotEmpty
        ? derived
        : widget.metadata.standardSpec.trim();
    try {
      await widget.onSave(
        ItemMetadata(
          itemId: widget.item.id,
          measurementUnit: _measurementUnit.trim(),
          sensorTool: _sensorTool.trim(),
          standardSpec: effectiveStandard,
          safetyCritical: _safetyCritical,
          multiPoint: _multiPoint,
          maxTyreAgeYears: parsedTyre,
          allowFreeTextNote: false,
          sortOrder: parsedOrder ?? 0,
          guideImageId: '',
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.accent,
          content: Text(
            strings(CommonKeys.buttonSave),
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.danger,
          content: Text(
            itemCreateFailureMessage(strings, error),
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildReadOnlyStandardRow(
    BuildContext context,
    UiStrings strings,
    PtType type,
  ) {
    final derived = deriveStandardSpec(widget.bands);
    final legacy = widget.metadata.standardSpec.trim();
    final isLegacy = derived.isEmpty && legacy.isNotEmpty;
    final display = derived.isNotEmpty
        ? derived
        : (legacy.isNotEmpty ? legacy : '—');
    return Padding(
      key: const Key('item-edit-standard-readonly'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              strings(PlatformAdminKeys.fieldItemStandardSpecEn),
              style: type.meta,
            ),
          ),
          if (isLegacy) ...[
            PtPill(
              key: const Key('item-edit-legacy-standard-note'),
              label: strings(PlatformAdminKeys.legacyStandard),
              tone: PtTone.warning,
              showDot: false,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                display,
                textAlign: TextAlign.end,
                style: type.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final categories =
        ref.watch(categoriesProvider).asData?.value ??
        const <PlatformCategory>[];
    final languageCode = Localizations.localeOf(context).languageCode;
    final categoryName =
        categories
            .where((c) => c.id == widget.item.categoryId)
            .firstOrNull
            ?.nameFor(languageCode) ??
        (widget.item.categoryLabelEn.isNotEmpty
            ? widget.item.categoryLabelEn
            : widget.item.categoryId);

    return PtSurface(
      key: const Key('item-edit-basics-card'),
      header: Text(
        strings(PlatformAdminKeys.sectionItemBasics),
        style: type.panelTitle,
      ),
      child: IgnorePointer(
        ignoring: !widget.editable,
        child: Opacity(
          opacity: widget.editable ? 1.0 : 0.65,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                key: const Key('item-edit-category'),
                children: [
                  Text(strings(CommonKeys.labelCategory), style: type.meta),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      categoryName,
                      textAlign: TextAlign.end,
                      style: type.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final twoCol = constraints.maxWidth >= PtBreakpoints.phone;
                  final unit = MeasurementUnitPicker(
                    key: const Key('item-edit-unit'),
                    value: _measurementUnit,
                    enabled: widget.editable,
                    onChanged: (v) => setState(() => _measurementUnit = v),
                  );
                  final sensor = EquipmentToolPicker(
                    key: const Key('item-edit-sensor'),
                    value: _sensorTool,
                    enabled: widget.editable,
                    onChanged: (v) => setState(() => _sensorTool = v),
                  );
                  if (!twoCol) {
                    return Column(
                      children: [unit, const SizedBox(height: 16), sensor],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: unit),
                      const SizedBox(width: 16),
                      Expanded(child: sensor),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              _buildReadOnlyStandardRow(context, strings, type),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final twoCol = constraints.maxWidth >= PtBreakpoints.phone;
                  final tyreAge = PtField(
                    key: const Key('item-edit-max-tyre-age'),
                    label: strings(PlatformAdminKeys.fieldItemMaxTyreAge),
                    controller: _maxTyreAge,
                    focusNode: _maxTyreAgeFocus,
                    errorText: _maxTyreAgeError,
                  );
                  final sortOrder = PtField(
                    key: const Key('item-edit-sort-order'),
                    label: strings(PlatformAdminKeys.fieldCategoryOrder),
                    controller: _sortOrder,
                    focusNode: _sortOrderFocus,
                    errorText: _sortOrderError,
                  );
                  if (!twoCol) {
                    return Column(
                      children: [
                        tyreAge,
                        const SizedBox(height: 16),
                        sortOrder,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: tyreAge),
                      const SizedBox(width: 16),
                      Expanded(child: sortOrder),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _BasicsToggleChip(
                    key: const Key('item-edit-toggle-safety'),
                    label: strings(PlatformAdminKeys.badgeSafetyCritical),
                    selected: _safetyCritical,
                    enabled: widget.editable,
                    onTap: () =>
                        setState(() => _safetyCritical = !_safetyCritical),
                  ),
                  _BasicsToggleChip(
                    key: const Key('item-edit-toggle-multipoint'),
                    label: strings(PlatformAdminKeys.fieldItemMultiPoint),
                    selected: _multiPoint,
                    enabled: widget.editable,
                    onTap: () => setState(() => _multiPoint = !_multiPoint),
                  ),
                ],
              ),
              if (widget.editable) ...[
                const SizedBox(height: 20),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: PtButton(
                    key: const Key('item-edit-basics-save'),
                    label: strings(CommonKeys.buttonSave),
                    variant: PtButtonVariant.tonal,
                    busy: _saving,
                    onPressed: _saving ? null : save,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BasicsToggleChip extends StatelessWidget {
  const _BasicsToggleChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Material(
      color: selected ? PtPalette.accentSoft : PtPalette.card,
      borderRadius: BorderRadius.circular(PtShape.pill),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(PtShape.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PtShape.pill),
            border: Border.all(
              color: selected ? PtPalette.accent : PtPalette.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 16,
                color: selected ? PtPalette.accent : PtPalette.muted,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: type.meta.copyWith(
                  color: selected ? PtPalette.accent : PtPalette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceContentSection extends ConsumerStatefulWidget {
  const _SourceContentSection({
    super.key,
    required this.label,
    required this.instruction,
    required this.editable,
    required this.onSave,
  });

  final String label;
  final String instruction;
  final bool editable;
  final Future<void> Function(String label, String instruction) onSave;

  @override
  ConsumerState<_SourceContentSection> createState() =>
      _SourceContentSectionState();
}

class _SourceContentSectionState extends ConsumerState<_SourceContentSection> {
  late final TextEditingController _label;
  late final TextEditingController _instruction;
  final _labelFocus = FocusNode();
  String? _labelError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.label);
    _instruction = TextEditingController(text: widget.instruction);
  }

  @override
  void didUpdateWidget(covariant _SourceContentSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label) _label.text = widget.label;
    if (oldWidget.instruction != widget.instruction) {
      _instruction.text = widget.instruction;
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _instruction.dispose();
    _labelFocus.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (_saving || !widget.editable) return;
    final strings = ref.read(uiStringsProvider);
    final label = _label.text.trim();
    if (label.isEmpty) {
      setState(() => _labelError = strings(CommonKeys.validationRequired));
      _labelFocus.requestFocus();
      return;
    }
    setState(() {
      _labelError = null;
      _saving = true;
    });
    try {
      await widget.onSave(label, _instruction.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.accent,
          content: Text(
            strings(CommonKeys.buttonSave),
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.danger,
          content: Text(
            itemCreateFailureMessage(strings, error),
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtSurface(
          key: const Key('item-edit-content-card'),
          header: Text(
            strings(PlatformAdminKeys.stepItemContent),
            style: type.panelTitle,
          ),
          child: IgnorePointer(
            ignoring: !widget.editable,
            child: Opacity(
              opacity: widget.editable ? 1.0 : 0.65,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PtField(
                    key: const Key('item-edit-label'),
                    label: '${strings(PlatformAdminKeys.fieldItemLabelEn)} *',
                    controller: _label,
                    focusNode: _labelFocus,
                    errorText: _labelError,
                    onChanged: (_) {
                      if (_labelError != null) {
                        setState(() => _labelError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  PtField(
                    key: const Key('item-edit-instruction'),
                    label: strings(PlatformAdminKeys.fieldItemInstructionEn),
                    controller: _instruction,
                  ),
                  if (widget.editable) ...[
                    const SizedBox(height: 20),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: PtButton(
                        key: const Key('item-edit-content-save'),
                        label: strings(CommonKeys.buttonSave),
                        variant: PtButtonVariant.tonal,
                        busy: _saving,
                        onPressed: _saving ? null : save,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
