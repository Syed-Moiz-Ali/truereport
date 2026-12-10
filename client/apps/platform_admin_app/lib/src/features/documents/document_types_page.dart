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

/// Auto-slugs an authored document type name into an uppercase `A-Z0-9_` code.
String slugDocumentTypeCode(String raw) {
  final upper = raw.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), '_');
  final collapsed = upper.replaceAll(RegExp(r'_+'), '_');
  return collapsed.replaceAll(RegExp(r'^_+|_+$'), '');
}

/// Document types management page at `/reports/document-types`.
class DocumentTypesPage extends ConsumerStatefulWidget {
  const DocumentTypesPage({super.key});

  @override
  ConsumerState<DocumentTypesPage> createState() => _DocumentTypesPageState();
}

class _DocumentTypesPageState extends ConsumerState<DocumentTypesPage> {
  bool _busy = false;

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  String _localizedName(ReportDocumentType item, String languageCode) {
    final direct = item.translations['name']?[languageCode]?.trim() ?? '';
    if (direct.isNotEmpty) return direct;
    if (item.nameEn.trim().isNotEmpty) return item.nameEn.trim();
    return item.code;
  }

  Future<void> _openEditor([
    ReportDocumentType? initial,
    int nextOrder = 0,
  ]) async {
    final strings = ref.read(uiStringsProvider);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DocumentTypeEditorSheet(
        initial: initial,
        nextOrder: nextOrder,
      ),
    );
    if (saved == true && mounted) {
      _showToast(strings(CommonKeys.buttonSave));
    }
  }

  Future<void> _retire(ReportDocumentType item) async {
    final strings = ref.read(uiStringsProvider);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PtSheet(
        key: const Key('document-type-retire-sheet'),
        title: strings(PlatformAdminKeys.buttonRetire),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings(PlatformAdminKeys.dialogRetireConfirm),
              style: context.ptType.body,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 8),
                PtButton(
                  key: const Key('document-type-retire-confirm'),
                  label: strings(PlatformAdminKeys.buttonRetire),
                  variant: PtButtonVariant.danger,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(platformConfigActionsProvider).retireDocumentType(item.id);
      if (!mounted) return;
      _showToast(strings(PlatformAdminKeys.buttonRetire));
    } catch (error) {
      if (!mounted) return;
      _showToast(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _activate(ReportDocumentType item) async {
    final strings = ref.read(uiStringsProvider);
    setState(() => _busy = true);
    try {
      await ref.read(platformConfigActionsProvider).saveDocumentType(
        id: item.id,
        code: item.code,
        name: item.nameEn,
        required: item.required,
        sortOrder: item.sortOrder,
        active: true,
      );
      if (!mounted) return;
      _showToast(strings(PlatformAdminKeys.buttonContentActivate));
    } catch (error) {
      if (!mounted) return;
      _showToast(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reorder(
    List<ReportDocumentType> sorted,
    int index,
    int delta,
  ) async {
    final target = index + delta;
    if (target < 0 || target >= sorted.length || _busy) return;
    final ids = sorted.map((e) => e.id).toList();
    final id = ids.removeAt(index);
    ids.insert(target, id);
    setState(() => _busy = true);
    try {
      await ref.read(platformConfigApiProvider).reorderDocumentTypes(ids);
      ref.invalidate(documentTypesProvider);
    } catch (error) {
      if (!mounted) return;
      _showToast(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final typesAsync = ref.watch(documentTypesProvider);
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final languageCode = Localizations.localeOf(context).languageCode;

    final items = typesAsync.asData?.value;
    final sorted = items == null
        ? const <ReportDocumentType>[]
        : ([...items]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)));
    final requiredCount = sorted.where((e) => e.required).length;
    final activeCount = sorted
        .where((e) => e.status.toUpperCase() == 'ACTIVE')
        .length;

    final subtitle = items == null
        ? strings(PlatformAdminKeys.sectionReportsDocuments)
        : '${sorted.length} ${strings(PlatformAdminKeys.pageDocumentTypesTitle)} · '
              '$requiredCount ${strings(CommonKeys.validationRequired)} · '
              '$activeCount ${strings(PlatformAdminKeys.buttonContentActivate)}';

    final addButton = PtButton(
      key: const Key('document-type-add'),
      label: strings(PlatformAdminKeys.buttonDocumentTypeAdd),
      icon: Icons.add_rounded,
      onPressed: _busy ? null : () => _openEditor(null, sorted.length),
    );

    final floatingAction = !isDesktop
        ? PtFloatingAction(
            key: const Key('document-type-add'),
            label: strings(PlatformAdminKeys.buttonDocumentTypeAdd),
            icon: Icons.add_rounded,
            onPressed: _busy ? null : () => _openEditor(null, sorted.length),
          )
        : null;

    return PtShell(
      currentRoute: '/reports/document-types',
      onNavigate: _navigate,
      floatingAction: floatingAction,
      child: SingleChildScrollView(
        padding: context.ptGutterInsets.add(
          EdgeInsets.only(top: 24, bottom: isDesktop ? 32 : 180),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: PtLayout.maxContent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isDesktop)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings(
                                PlatformAdminKeys.pageDocumentTypesTitle,
                              ),
                              style: type.display,
                            ),
                            const SizedBox(height: 4),
                            Text(subtitle, style: type.meta),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      addButton,
                    ],
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings(PlatformAdminKeys.pageDocumentTypesTitle),
                        style: type.display,
                      ),
                      const SizedBox(height: 4),
                      Text(subtitle, style: type.meta),
                    ],
                  ),
                const SizedBox(height: 20),
                typesAsync.when(
                  loading: () => const PtSkeleton(
                    key: Key('document-types-loading'),
                    height: 280,
                  ),
                  error: (error, _) => PtError(
                    key: const Key('document-types-error'),
                    message: error.toString(),
                    retryLabel: strings(CommonKeys.buttonRetry),
                    onRetry: () => ref.invalidate(documentTypesProvider),
                  ),
                  data: (_) {
                    if (sorted.isEmpty) {
                      return PtEmpty(
                        key: const Key('document-types-empty'),
                        icon: Icons.description_outlined,
                        title: strings(CommonKeys.emptyTitle),
                        message: strings(
                          PlatformAdminKeys.sectionReportsDocuments,
                        ),
                        action: isDesktop
                            ? PtButton(
                                label: strings(
                                  PlatformAdminKeys.buttonDocumentTypeAdd,
                                ),
                                variant: PtButtonVariant.tonal,
                                onPressed: () => _openEditor(null, 0),
                              )
                            : null,
                      );
                    }
                    return PtSurface(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < sorted.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            _buildRow(
                              context,
                              strings,
                              type,
                              sorted,
                              i,
                              languageCode: languageCode,
                              checklistRecords: checklistRecords,
                              isDesktop: isDesktop,
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    UiStrings strings,
    PtType type,
    List<ReportDocumentType> sorted,
    int index, {
    required String languageCode,
    required Iterable<ReferenceRecord>? checklistRecords,
    required bool isDesktop,
  }) {
    final item = sorted[index];
    final active = item.status.toUpperCase() == 'ACTIVE';
    final statusTone = ptToneFromString(
      referenceRecordForStatus(checklistRecords, item.status)?.tone,
    );
    final name = _localizedName(item, languageCode);

    return Padding(
      key: Key('document-type-row-${item.code}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                    Text(name, style: type.cardTitle),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        item.code,
                        style: type.micro.copyWith(color: PtPalette.muted),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PtIconButton(
                    key: Key('document-type-up-${item.code}'),
                    icon: Icons.arrow_upward_rounded,
                    semanticLabel: strings(CommonKeys.buttonMoveUp),
                    onPressed: !_busy && index > 0
                        ? () => _reorder(sorted, index, -1)
                        : null,
                  ),
                  PtIconButton(
                    key: Key('document-type-down-${item.code}'),
                    icon: Icons.arrow_downward_rounded,
                    semanticLabel: strings(CommonKeys.buttonMoveDown),
                    onPressed: !_busy && index < sorted.length - 1
                        ? () => _reorder(sorted, index, 1)
                        : null,
                  ),
                  PtIconButton(
                    key: Key('document-type-edit-${item.code}'),
                    icon: Icons.edit_outlined,
                    semanticLabel: strings(CommonKeys.buttonEdit),
                    onPressed: _busy ? null : () => _openEditor(item),
                  ),
                  PtIconButton(
                    key: Key(
                      active
                          ? 'document-type-retire-${item.code}'
                          : 'document-type-activate-${item.code}',
                    ),
                    icon: active
                        ? Icons.block_outlined
                        : Icons.check_circle_outlined,
                    semanticLabel: strings(
                      active
                          ? PlatformAdminKeys.buttonRetire
                          : PlatformAdminKeys.buttonContentActivate,
                    ),
                    onPressed: _busy
                        ? null
                        : () => active ? _retire(item) : _activate(item),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (item.required)
                PtPill(
                  label: strings(CommonKeys.validationRequired),
                  tone: PtTone.info,
                  showDot: false,
                ),
              PtPill(
                label: checklistStatusLabel(ref, item.status),
                tone: statusTone,
              ),
              PtPill(label: '#${item.sortOrder}', showDot: false),
            ],
          ),
        ],
      ),
    );
  }
}

class _DocumentTypeEditorSheet extends ConsumerStatefulWidget {
  const _DocumentTypeEditorSheet({
    required this.initial,
    required this.nextOrder,
  });

  final ReportDocumentType? initial;
  final int nextOrder;

  @override
  ConsumerState<_DocumentTypeEditorSheet> createState() =>
      _DocumentTypeEditorSheetState();
}

class _DocumentTypeEditorSheetState
    extends ConsumerState<_DocumentTypeEditorSheet> {
  late final TextEditingController _name;
  final _nameFocus = FocusNode();
  late bool _required;
  String? _nameError;
  String? _submitError;
  bool _saving = false;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial?.nameEn ?? '');
    _required = widget.initial?.required ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  String get _effectiveCode =>
      _isEditing ? widget.initial!.code : slugDocumentTypeCode(_name.text);

  Future<void> _submit(UiStrings strings) async {
    final name = _name.text.trim();
    final code = _effectiveCode;
    if (name.isEmpty || code.isEmpty) {
      setState(() => _nameError = strings(CommonKeys.validationRequired));
      _nameFocus.requestFocus();
      return;
    }

    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      await ref.read(platformConfigActionsProvider).saveDocumentType(
        id: widget.initial?.id,
        code: code,
        name: name,
        required: _required,
        sortOrder: widget.initial?.sortOrder ?? widget.nextOrder,
        active: widget.initial == null
            ? true
            : widget.initial!.status.toUpperCase() == 'ACTIVE',
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;

    return PtSheet(
      key: const Key('document-type-editor-sheet'),
      title: _isEditing
          ? strings(CommonKeys.buttonEdit)
          : strings(PlatformAdminKeys.buttonDocumentTypeAdd),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_submitError != null) ...[
            PtBanner(tone: PtTone.danger, message: _submitError!),
            const SizedBox(height: 12),
          ],
          PtField(
            key: const Key('document-type-name'),
            label: '${strings(PlatformAdminKeys.fieldItemLabelEn)} *',
            controller: _name,
            focusNode: _nameFocus,
            errorText: _nameError,
            onChanged: (_) => setState(() => _nameError = null),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.fieldIssueCode),
                  style: type.meta,
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  _effectiveCode.isEmpty ? '—' : _effectiveCode,
                  key: const Key('document-type-code'),
                  style: type.meta.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilterChip(
            key: const Key('document-type-required'),
            label: Text(strings(CommonKeys.validationRequired)),
            selected: _required,
            onSelected: _saving
                ? null
                : (v) => setState(() => _required = v),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PtButton(
                label: strings(CommonKeys.buttonCancel),
                variant: PtButtonVariant.ghost,
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 8),
              PtButton(
                key: const Key('document-type-editor-save'),
                label: strings(CommonKeys.buttonSave),
                busy: _saving,
                onPressed: _saving ? null : () => _submit(strings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
