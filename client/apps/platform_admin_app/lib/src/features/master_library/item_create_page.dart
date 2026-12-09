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
import '../checklist/checklist_chrome.dart';
import '../localization/translation_issue_dialog.dart';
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
  final _unitController = TextEditingController();
  final _sensorController = TextEditingController();

  final _codeFocus = FocusNode();
  final _categoryFocus = FocusNode();
  final _labelFocus = FocusNode();

  String _categoryId = '';
  bool _codeTouched = false;
  bool _safetyCritical = false;
  bool _multiPoint = false;
  bool _allowFreeTextNote = false;
  late bool _advancedOpen;
  bool _saving = false;

  String? _codeError;
  String? _categoryError;
  String? _labelError;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _advancedOpen = widget.initialAdvancedOpen;
    _labelController.addListener(_onLabelChanged);
    _codeController.addListener(_onFieldEdited);
    _instructionController.addListener(_onFieldEdited);
    _unitController.addListener(_onFieldEdited);
    _sensorController.addListener(_onFieldEdited);
  }

  @override
  void dispose() {
    _labelController.removeListener(_onLabelChanged);
    _codeController.dispose();
    _labelController.dispose();
    _instructionController.dispose();
    _unitController.dispose();
    _sensorController.dispose();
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
    if (_saving) return;

    setState(() => _saving = true);
    try {
      final actions = ref.read(platformConfigActionsProvider);
      final enumRecords = await ref.read(enumsProvider('result').future);
      final resultOptions = <String>[
        for (final r in enumRecords)
          if (r.selectable) r.code,
      ];

      final PlatformItemDetail detail;
      try {
        detail = await actions.createItem(<String, dynamic>{
          'stableCode': _codeController.text.trim(),
          'categoryId': _categoryId,
          'label': _labelController.text.trim(),
          'instruction': _instructionController.text.trim(),
          'standardSpec': '',
          'sampleData': false,
          'resultOptions': resultOptions,
          'severityPolicy': '{}',
          'applicability': '{}',
          'reasonCodes': const <String>[],
          'noteRequirement': _allowFreeTextNote ? 'OPTIONAL' : 'NONE',
          'evidenceRequirement': 'NONE',
          'minPhotos': 0,
          'equipmentIds': const <String>[],
          'guideImageId': null,
          'measurementUnit': _unitController.text.trim(),
          'sensorTool': _sensorController.text.trim(),
          'safetyCritical': _safetyCritical,
          'multiPoint': _multiPoint,
          'maxTyreAgeYears': null,
          'allowFreeTextNote': _allowFreeTextNote,
          'sortOrder': 0,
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
            _showSnack(
              itemCreateFailureMessage(strings, error),
              isError: true,
            );
          }
          if (!mounted) return;
          _navigate('/checklist/items/${detail.item.id}/edit');
          return;
        }
      }

      if (!mounted) return;
      _showSnack(
        publish
            ? strings(PlatformAdminKeys.toastItemPublished)
            : strings(PlatformAdminKeys.toastItemCreated),
      );
      _navigate('/checklist/items/${detail.item.id}/edit');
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
    final bottomPad = isDesktop ? 32.0 : 96.0;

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

    final unitField = PtField(
      key: const Key('item-new-unit'),
      label: strings(PlatformAdminKeys.fieldItemMeasurementUnit),
      helperText: strings(PlatformAdminKeys.fieldItemUnitHelper),
      controller: _unitController,
    );
    final sensorField = PtField(
      key: const Key('item-new-sensor'),
      label: strings(PlatformAdminKeys.fieldItemSensorTool),
      helperText: strings(PlatformAdminKeys.fieldItemSensorHelper),
      controller: _sensorController,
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
      child: Column(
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
      ),
    );

    final advancedCard = PtSurface(
      key: const Key('item-new-advanced-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('item-new-advanced-toggle'),
            onTap: () => setState(() => _advancedOpen = !_advancedOpen),
            borderRadius: BorderRadius.circular(PtShape.control),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings(PlatformAdminKeys.sectionItemCreateOptional),
                        style: type.panelTitle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings(
                          PlatformAdminKeys.sectionItemCreateOptionalBody,
                        ),
                        style: type.meta,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  _advancedOpen
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  color: PtPalette.muted,
                ),
              ],
            ),
          ),
          if (_advancedOpen) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _ToggleChip(
                  key: const Key('item-new-toggle-safety'),
                  label: strings(PlatformAdminKeys.badgeSafetyCritical),
                  selected: _safetyCritical,
                  onTap: () =>
                      setState(() => _safetyCritical = !_safetyCritical),
                ),
                _ToggleChip(
                  key: const Key('item-new-toggle-multipoint'),
                  label: strings(PlatformAdminKeys.fieldItemMultiPoint),
                  selected: _multiPoint,
                  onTap: () => setState(() => _multiPoint = !_multiPoint),
                ),
                _ToggleChip(
                  key: const Key('item-new-toggle-freetext'),
                  label: strings(PlatformAdminKeys.fieldItemAllowFreeText),
                  selected: _allowFreeTextNote,
                  onTap: () => setState(
                    () => _allowFreeTextNote = !_allowFreeTextNote,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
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
          ? Text(
              strings(PlatformAdminKeys.previewItemEmpty),
              style: type.meta,
            )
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
                    if (_safetyCritical)
                      PtPill(
                        label: strings(PlatformAdminKeys.badgeSafetyCritical),
                        tone: PtTone.warning,
                      ),
                    if (_unitController.text.trim().isNotEmpty)
                      PtPill(
                        label: _unitController.text.trim(),
                        showDot: false,
                      ),
                    if (_sensorController.text.trim().isNotEmpty)
                      PtPill(
                        label: _sensorController.text.trim(),
                        showDot: false,
                      ),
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
            Align(alignment: AlignmentDirectional.centerStart, child: draftButton),
          ],
        ],
      ),
    );

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        identityCard,
        const SizedBox(height: 16),
        contentCard,
        const SizedBox(height: 16),
        advancedCard,
      ],
    );

    final sideColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        previewCard,
        const SizedBox(height: 16),
        nextCard,
      ],
    );

    return PtShell(
      currentRoute: '/checklist/items',
      onNavigate: _navigate,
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
                  onPressed: _saving ? null : () => _navigate('/checklist/items'),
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
            const SizedBox(height: 16),
            const ChecklistTabBar(currentRoute: '/checklist/items'),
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

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Material(
      color: selected ? PtPalette.accentSoft : PtPalette.card,
      borderRadius: BorderRadius.circular(PtShape.pill),
      child: InkWell(
        onTap: onTap,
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
