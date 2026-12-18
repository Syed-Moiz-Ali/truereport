import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../localization/inline_translation_models.dart';
import '../localization/inline_translation_tabs.dart';
import '../localization/translation_issue_dialog.dart';
import 'item_create_advanced_card.dart';
import 'item_parameter_pickers.dart';
import 'item_preset_chooser.dart';
import 'item_presets.dart';
import 'master_item_error_messages.dart';

/// New checklist item flow (`/checklist/items/new`) built from Control Room
/// primitives inside [PtShell].
class ItemCreatePage extends ConsumerStatefulWidget {
  const ItemCreatePage({super.key, this.initialAdvancedOpen = false});

  final bool initialAdvancedOpen;

  @override
  ConsumerState<ItemCreatePage> createState() => _ItemCreatePageState();
}

class _ItemCreatePageState extends ConsumerState<ItemCreatePage> {
  final _codeController = TextEditingController();
  final _labelController = TextEditingController();
  final _instructionController = TextEditingController();

  final _codeFocus = FocusNode();
  final _categoryFocus = FocusNode();
  final _labelFocus = FocusNode();

  final _advancedKey = GlobalKey<ItemCreateAdvancedCardState>();

  String _categoryId = '';
  String _measurementUnit = '';
  String _sensorTool = '';
  bool _codeTouched = false;
  ItemPreset _preset = ItemPreset.checklist;
  bool _saving = false;
  Map<String, Map<String, String>> _translations = const {};

  String? _codeError;
  String? _categoryError;
  String? _labelError;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _labelController.addListener(_onLabelChanged);
    _codeController.addListener(_onFieldEdited);
    _instructionController.addListener(_onFieldEdited);
  }

  @override
  void dispose() {
    _labelController.removeListener(_onLabelChanged);
    _codeController.dispose();
    _labelController.dispose();
    _instructionController.dispose();
    _codeFocus.dispose();
    _categoryFocus.dispose();
    _labelFocus.dispose();
    super.dispose();
  }

  void _onFieldEdited() {
    if (mounted) setState(() {});
  }

  void _onLabelChanged() {
    if (!_codeTouched) {
      final next = _slugify(_labelController.text);
      if (next != _codeController.text) {
        _codeController.text = next;
      }
    }
    if (mounted) setState(() {});
  }

  static String _slugify(String input) {
    final upper = input.toUpperCase().trim();
    final replaced = upper
        .replaceAll(RegExp('[^A-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return replaced.length <= 60 ? replaced : replaced.substring(0, 60);
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  /// Opens the editor step the chosen preset emphasises: bands for
  /// measurement, evidence for visual, issue fields for functional/checklist.
  void _openEditor(String itemId) {
    _navigate(
      '/checklist/items/$itemId/edit?step=${_preset.defaults.nextStep}',
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? PtPalette.danger : PtPalette.ink,
        ),
      );
  }

  bool _validateAndFocus(UiStrings strings) {
    final code = _codeController.text.trim();
    final label = _labelController.text.trim();
    final codeErr = (code.isEmpty || code.length > 60)
        ? strings(CommonKeys.validationRequired)
        : null;
    final catErr = _categoryId.isEmpty
        ? strings(CommonKeys.validationRequired)
        : null;
    final labelErr = label.isEmpty
        ? strings(CommonKeys.validationRequired)
        : null;

    setState(() {
      _codeError = codeErr;
      _categoryError = catErr;
      _labelError = labelErr;
      _serverError = null;
    });

    if (codeErr != null) {
      _codeFocus.requestFocus();
      return false;
    }
    if (catErr != null) {
      _categoryFocus.requestFocus();
      return false;
    }
    if (labelErr != null) {
      _labelFocus.requestFocus();
      return false;
    }
    return true;
  }

  Future<void> _save({required bool publish}) async {
    final strings = ref.read(uiStringsProvider);
    if (!_validateAndFocus(strings)) return;
    if (!(_advancedKey.currentState?.validate() ?? true)) return;
    if (_saving) return;

    setState(() => _saving = true);
    try {
      final actions = ref.read(platformConfigActionsProvider);
      final enumRecords = await ref.read(enumsProvider('result').future);
      final servedOptions = <String>[
        for (final r in enumRecords)
          if (r.selectable) r.code,
      ];
      final advanced =
          _advancedKey.currentState?.values ??
          ItemAdvancedValues.defaults(_preset);
      final chosenOptions = advanced.resultOptions
          .where(servedOptions.contains)
          .toList(growable: false);

      final PlatformItemDetail detail;
      try {
        detail = await actions.createItem(<String, dynamic>{
          'stableCode': _codeController.text.trim(),
          'categoryId': _categoryId,
          'label': _labelController.text.trim(),
          'instruction': _instructionController.text.trim(),
          'standardSpec': advanced.standardSpec,
          'sampleData': false,
          'resultOptions': chosenOptions.isEmpty
              ? servedOptions
              : chosenOptions,
          'severityPolicy': advanced.severityPolicy,
          'applicability': advanced.applicability,
          'reasonCodes': const <String>[],
          'noteRequirement': advanced.noteRequirement,
          'evidenceRequirement': advanced.evidenceRequirement,
          'minPhotos': advanced.minPhotos,
          'equipmentIds': const <String>[],
          'guideImageId': null,
          'measurementUnit': _measurementUnit,
          'sensorTool': _sensorTool,
          'safetyCritical': advanced.safetyCritical,
          'multiPoint': advanced.multiPoint,
          'maxTyreAgeYears': advanced.maxTyreAgeYears,
          'allowFreeTextNote': advanced.allowFreeTextNote,
          'sortOrder': 0,
          if (_translations.isNotEmpty) 'translations': _translations,
        });
      } catch (error) {
        if (!mounted) return;
        setState(() => _serverError = itemCreateFailureMessage(strings, error));
        return;
      }

      final versionId = detail.draftVersion?.id ?? detail.versions.first.id;
      if (publish) {
        try {
          await actions.publishItem(detail.item.id, versionId);
        } catch (error) {
          if (!mounted) return;
          if (error is AppFailure &&
              error.code == 'TRANSLATION_REVIEW_REQUIRED') {
            await showTranslationIssuesDialog(context, error);
          } else {
            _showSnack(itemCreateFailureMessage(strings, error), isError: true);
          }
          if (!mounted) return;
          _openEditor(detail.item.id);
          return;
        }
      }

      if (!mounted) return;
      _showSnack(
        publish
            ? strings(PlatformAdminKeys.toastItemPublished)
            : strings(PlatformAdminKeys.toastItemCreated),
      );
      _openEditor(detail.item.id);
    } catch (error) {
      if (!mounted) return;
      setState(() => _serverError = itemCreateFailureMessage(strings, error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final categories =
        ref.watch(categoriesProvider).asData?.value ??
        const <PlatformCategory>[];
    final languageCode = Localizations.localeOf(context).languageCode;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final isTabletUp = width >= PtBreakpoints.phone;
    final bottomPad = isDesktop ? 32.0 : 180.0;

    final draftButton = PtButton(
      key: const Key('item-create-draft'),
      label: strings(PlatformAdminKeys.buttonItemCreateDraft),
      variant: PtButtonVariant.tonal,
      busy: _saving,
      onPressed: _saving ? null : () => _save(publish: false),
    );
    final publishButton = PtButton(
      key: const Key('item-create-publish'),
      label: strings(PlatformAdminKeys.buttonItemCreatePublish),
      busy: _saving,
      onPressed: _saving ? null : () => _save(publish: true),
    );

    final identityCard = PtSurface(
      key: const Key('item-new-identity-card'),
      header: Text(
        strings(PlatformAdminKeys.sectionItemCreateIdentity),
        style: type.panelTitle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: PtField(
              key: const Key('item-new-code'),
              label: '${strings(PlatformAdminKeys.fieldItemCode)} *',
              helperText: strings(PlatformAdminKeys.fieldItemCodeHelper),
              controller: _codeController,
              focusNode: _codeFocus,
              errorText: _codeError,
              onChanged: (_) {
                _codeTouched = true;
                if (_codeError != null) setState(() => _codeError = null);
              },
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${strings(CommonKeys.labelCategory)} *',
            style: type.meta.copyWith(color: PtPalette.ink),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: const Key('item-new-category'),
            focusNode: _categoryFocus,
            initialValue: categories.any((c) => c.id == _categoryId)
                ? _categoryId
                : null,
            isExpanded: true,
            style: type.body,
            hint: Text(
              strings(PlatformAdminKeys.fieldCategorySelect),
              style: type.body.copyWith(color: PtPalette.muted),
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: PtPalette.card,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PtShape.field),
                borderSide: BorderSide(
                  color: _categoryError != null
                      ? PtPalette.danger
                      : PtPalette.border,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PtShape.field),
                borderSide: BorderSide(
                  color: _categoryError != null
                      ? PtPalette.danger
                      : PtPalette.focus,
                  width: 2,
                ),
              ),
            ),
            items: [
              for (final cat in categories)
                DropdownMenuItem<String>(
                  value: cat.id,
                  child: Text(
                    cat.nameFor(languageCode),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              setState(() {
                _categoryId = value ?? '';
                if (_categoryError != null) _categoryError = null;
              });
            },
          ),
          if (_categoryError != null) ...[
            const SizedBox(height: 4),
            Text(
              _categoryError!,
              style: type.micro.copyWith(color: PtPalette.danger),
            ),
          ],
        ],
      ),
    );

    final unitField = MeasurementUnitPicker(
      key: const Key('item-new-unit'),
      value: _measurementUnit,
      onChanged: (value) => setState(() => _measurementUnit = value),
    );
    final sensorField = EquipmentToolPicker(
      key: const Key('item-new-sensor'),
      value: _sensorTool,
      onChanged: (value) => setState(() => _sensorTool = value),
    );

    final contentCard = PtSurface(
      key: const Key('item-new-content-card'),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strings(PlatformAdminKeys.sectionItemCreateContent),
            style: type.panelTitle,
          ),
          const SizedBox(height: 2),
          Text(
            strings(PlatformAdminKeys.sectionItemCreateContentBody),
            style: type.meta,
          ),
        ],
      ),
      child: InlineTranslationTabs(
        key: const Key('item-new-translation-tabs'),
        entityType: 'ITEM',
        fields: [
          TranslationFieldSpec(
            field: 'label',
            label: strings(PlatformAdminKeys.reviewFieldLabel),
            sourceText: _labelController.text.trim(),
          ),
          TranslationFieldSpec(
            field: 'instruction',
            label: strings(PlatformAdminKeys.reviewFieldInstruction),
            sourceText: _instructionController.text.trim(),
            multiline: true,
          ),
        ],
        onTranslationsChanged: (translations) =>
            setState(() => _translations = translations),
        sourceContent: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PtField(
              key: const Key('item-new-label'),
              label: '${strings(PlatformAdminKeys.fieldItemLabelEn)} *',
              controller: _labelController,
              focusNode: _labelFocus,
              errorText: _labelError,
              onChanged: (_) {
                if (_labelError != null) setState(() => _labelError = null);
              },
            ),
            const SizedBox(height: 16),
            PtField(
              key: const Key('item-new-instruction'),
              label: strings(PlatformAdminKeys.fieldItemInstructionEn),
              helperText: strings(PlatformAdminKeys.fieldItemInstructionHelper),
              controller: _instructionController,
            ),
            if (_preset.defaults.showsMeasurement) ...[
              const SizedBox(height: 16),
              if (isTabletUp)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: unitField),
                    const SizedBox(width: 12),
                    Expanded(child: sensorField),
                  ],
                )
              else ...[
                unitField,
                const SizedBox(height: 16),
                sensorField,
              ],
            ],
          ],
        ),
      ),
    );

    final advancedCard = ItemCreateAdvancedCard(
      key: _advancedKey,
      preset: _preset,
      unitField: unitField,
      sensorField: sensorField,
      initiallyOpen: widget.initialAdvancedOpen,
    );

    final selectedCategory = categories
        .where((c) => c.id == _categoryId)
        .firstOrNull;
    final hasPreviewContent =
        _codeController.text.trim().isNotEmpty &&
        selectedCategory != null &&
        _labelController.text.trim().isNotEmpty;

    final previewCard = PtSurface(
      key: const Key('item-new-preview-card'),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strings(PlatformAdminKeys.sectionItemCreatePreview),
            style: type.panelTitle,
          ),
          const SizedBox(height: 2),
          Text(
            strings(PlatformAdminKeys.sectionItemCreatePreviewBody),
            style: type.meta,
          ),
        ],
      ),
      child: !hasPreviewContent
          ? Text(strings(PlatformAdminKeys.previewItemEmpty), style: type.meta)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_labelController.text.trim(), style: type.cardTitle),
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(_codeController.text.trim(), style: type.micro),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    PtPill(
                      label: selectedCategory.nameFor(languageCode),
                      showDot: false,
                    ),
                    PtPill(
                      label: _preset.title(strings),
                      tone: PtTone.info,
                      showDot: false,
                    ),
                    if (_measurementUnit.isNotEmpty)
                      PtPill(label: _measurementUnit, showDot: false),
                    if (_sensorTool.isNotEmpty)
                      PtPill(label: _sensorTool, showDot: false),
                  ],
                ),
              ],
            ),
    );

    final nextCard = PtSurface(
      key: const Key('item-new-next-card'),
      header: Text(
        strings(PlatformAdminKeys.sectionItemCreateNext),
        style: type.panelTitle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings(PlatformAdminKeys.sectionItemCreateNextBody),
            style: type.body,
          ),
          if (!isDesktop) ...[
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: draftButton,
            ),
          ],
        ],
      ),
    );

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ItemPresetChooser(
          strings: strings,
          selected: _preset,
          onSelected: (preset) => setState(() => _preset = preset),
        ),
        const SizedBox(height: 16),
        identityCard,
        const SizedBox(height: 16),
        contentCard,
        const SizedBox(height: 16),
        advancedCard,
      ],
    );

    final sideColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [previewCard, const SizedBox(height: 16), nextCard],
    );

    return PtPageFrame(
      floatingAction: isDesktop
          ? null
          : PtFloatingAction(
              key: const Key('item-create-publish'),
              label: strings(PlatformAdminKeys.buttonItemCreatePublish),
              icon: Icons.publish_rounded,
              loading: _saving,
              onPressed: _saving ? null : () => _save(publish: true),
            ),
      child: SingleChildScrollView(
        padding: context.ptGutterInsets.add(
          EdgeInsets.only(top: 24, bottom: bottomPad),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                PtIconButton(
                  key: const Key('item-new-back'),
                  icon: Icons.arrow_back_rounded,
                  semanticLabel: strings(CommonKeys.buttonBack),
                  onPressed: _saving
                      ? null
                      : () => _navigate('/checklist/items'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings(PlatformAdminKeys.pageItemCreateTitle),
                        style: type.display,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings(PlatformAdminKeys.sectionItemCreateRequired),
                        style: type.meta,
                      ),
                    ],
                  ),
                ),
                if (isDesktop) ...[
                  const SizedBox(width: 12),
                  draftButton,
                  const SizedBox(width: 10),
                  publishButton,
                ],
              ],
            ),
            if (_serverError != null) ...[
              const SizedBox(height: 16),
              PtBanner(
                key: const Key('item-new-error'),
                tone: PtTone.danger,
                message: _serverError!,
              ),
            ],
            const SizedBox(height: 16),
            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: mainColumn),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: sideColumn),
                ],
              )
            else ...[
              mainColumn,
              const SizedBox(height: 16),
              sideColumn,
            ],
          ],
        ),
      ),
    );
  }
}

