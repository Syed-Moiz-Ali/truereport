import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../components/platform_nav.dart';
import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../checklist/checklist_chrome.dart';
import 'option_sets_detail.dart';
import 'option_sets_editors.dart';
import 'option_sets_filter_bar.dart';
import 'option_sets_list.dart';
import 'option_sets_logic.dart';
import 'option_sets_value_editor.dart';
import 'option_sets_values.dart';

export 'option_sets_logic.dart' show slugOptionCode;

/// Inspection Options workspace at `/checklist/option-sets`.
///
/// One merged listing replaces the old Checklist/Statuses/Enums tabs: kind,
/// status and search narrow it, the detail pane carries values and metadata,
/// and every action comes from the server capabilities DTO.
class OptionSetsPage extends ConsumerStatefulWidget {
  const OptionSetsPage({
    super.key,
    this.initialTab,
    this.initialSetId,
    this.initialQuery = '',
    this.initialKind,
    this.initialStatus,
    this.initialSort,
  });

  /// Legacy `?tab=` deep link; maps onto the kind filter.
  final String? initialTab;
  final String? initialSetId;
  final String initialQuery;
  final String? initialKind;
  final String? initialStatus;
  final String? initialSort;

  @override
  ConsumerState<OptionSetsPage> createState() => _OptionSetsPageState();
}

class _OptionSetsPageState extends ConsumerState<OptionSetsPage> {
  late final TextEditingController _search;
  late OptionSetKindFilter _kind;
  late OptionSetStatusFilter _status;
  late OptionSetSort _sort;
  String? _selectedSetId;
  String _query = '';
  bool _busy = false;
  bool _phoneSheetOpen = false;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery.trim();
    _search = TextEditingController(text: _query);
    _kind = _parseKind(widget.initialKind) ?? _kindFromTab(widget.initialTab);
    _status = _parseStatus(widget.initialStatus);
    _sort = widget.initialSort == 'desc'
        ? OptionSetSort.nameDesc
        : OptionSetSort.nameAsc;
    _selectedSetId = _cleanParam(widget.initialSetId);
  }

  @override
  void didUpdateWidget(covariant OptionSetsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSetId != widget.initialSetId) {
      _selectedSetId = _cleanParam(widget.initialSetId);
    }
    if (oldWidget.initialQuery != widget.initialQuery) {
      final next = widget.initialQuery.trim();
      if (next != _query) {
        _query = next;
        _search.text = next;
      }
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String? _cleanParam(String? raw) {
    final trimmed = raw?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  OptionSetKindFilter? _parseKind(String? raw) => switch (raw?.trim()) {
    'checklist' => OptionSetKindFilter.checklist,
    'statuses' || 'status' => OptionSetKindFilter.statuses,
    'enums' || 'enum' => OptionSetKindFilter.enums,
    'all' => OptionSetKindFilter.all,
    _ => null,
  };

  OptionSetKindFilter _kindFromTab(String? tab) =>
      _parseKind(tab) ?? OptionSetKindFilter.all;

  OptionSetStatusFilter _parseStatus(String? raw) => switch (raw?.trim()) {
    'active' => OptionSetStatusFilter.active,
    'draft' => OptionSetStatusFilter.draft,
    'retired' => OptionSetStatusFilter.retired,
    _ => OptionSetStatusFilter.all,
  };

  String _routeFor({String? setId, String? query}) {
    final params = <String, String>{
      if (setId != null && setId.isNotEmpty) 'set': setId,
      if ((query ?? _query).isNotEmpty) 'q': query ?? _query,
      if (_kind != OptionSetKindFilter.all) 'kind': _kind.name,
      if (_status != OptionSetStatusFilter.all) 'status': _status.name,
      if (_sort == OptionSetSort.nameDesc) 'sort': 'desc',
    };
    return Uri(
      path: '/checklist/option-sets',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  void _replaceUrl({String? setId, String? query}) {
    try {
      context.replace(_routeFor(setId: setId, query: query));
    } catch (_) {}
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _selectSet(OptionSet set) {
    if (_selectedSetId == set.id) return;
    setState(() => _selectedSetId = set.id);
    _replaceUrl(setId: set.id);
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _search.clear();
      _kind = OptionSetKindFilter.all;
      _status = OptionSetStatusFilter.all;
    });
    _replaceUrl(query: '');
  }

  bool get _canCreate =>
      platformWriteVisible(ref.watch(platformSubRoleProvider));

  Future<void> _openCreate() async {
    final sets = ref.read(optionSetsProvider).asData?.value ?? const [];
    await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OptionSetEditorSheet(
        existingCodes: {for (final set in sets) set.code.toUpperCase()},
        onSubmit: _createDraft,
      ),
    );
  }

  Future<void> _openEdit(OptionSet set) async {
    await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OptionSetEditorSheet(
        initial: set,
        onSubmit: (draft) => _updateSet(set, draft),
      ),
    );
  }

  Future<void> _createDraft(OptionSetDraft draft) async {
    final actions = ref.read(platformConfigActionsProvider);
    final created = await actions.createOptionSet({
      'code': draft.code,
      'name': draft.name,
      'setKind': 'BUSINESS',
      'status': draft.active ? 'ACTIVE' : 'DRAFT',
      if (draft.translations.isNotEmpty)
        'translations': {'name': draft.translations},
    });
    Object? valueError;
    for (var i = 0; i < draft.values.length; i++) {
      final value = draft.values[i];
      try {
        await actions.addOptionValue(created.id, {
          'code': value.code,
          'label': value.label,
          'sortOrder': i,
        });
      } on Object catch (error) {
        valueError ??= error;
      }
    }
    if (!mounted) return;
    setState(() => _selectedSetId = created.id);
    _replaceUrl(setId: created.id);
    if (valueError != null) {
      _showToast(_problemText(valueError), isError: true);
    } else {
      _showToast(_savedLabel);
    }
  }

  Future<void> _updateSet(OptionSet set, OptionSetDraft draft) async {
    final retired = set.status.trim().toUpperCase() == 'RETIRED';
    await ref.read(platformConfigActionsProvider).updateOptionSet(set.id, {
      'name': draft.name,
      if (!retired) 'status': draft.active ? 'ACTIVE' : 'DRAFT',
      if (draft.translations.isNotEmpty)
        'translations': {'name': draft.translations},
    });
    if (mounted) _showToast(_savedLabel);
  }

  Future<void> _duplicateSet(OptionSet set) async {
    final strings = ref.read(uiStringsProvider);
    final sets = ref.read(optionSetsProvider).asData?.value ?? const [];
    final code = mintCopyCode(set.code, sets.map((s) => s.code));
    setState(() => _busy = true);
    try {
      final actions = ref.read(platformConfigActionsProvider);
      final created = await actions.createOptionSet({
        'code': code,
        'name': '${set.nameEn} (${strings(CommonKeys.buttonCopy)})',
        'setKind': 'BUSINESS',
        'status': 'DRAFT',
        if (set.translations.isNotEmpty) 'translations': set.translations,
      });
      for (final value in set.values) {
        if (value.status.trim().toUpperCase() == 'RETIRED') continue;
        await actions.addOptionValue(created.id, {
          'code': value.code,
          'label': value.labelEn,
          'sortOrder': value.sortOrder,
          if (value.metadataJson.isNotEmpty) 'metadataJson': value.metadataJson,
          if (value.translations.isNotEmpty) 'translations': value.translations,
        });
      }
      ref.invalidate(optionSetsProvider);
      if (!mounted) return;
      setState(() => _selectedSetId = created.id);
      _replaceUrl(setId: created.id);
      _showToast(_savedLabel);
    } on Object catch (error) {
      if (mounted) _showToast(_problemText(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retireSet(OptionSet set) async {
    final confirmed = await _confirmRetire(
      'option-set-retire-sheet',
      'option-set-retire-confirm',
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(platformConfigActionsProvider).retireOptionSet(set.id);
      if (!mounted) return;
      if (_selectedSetId == set.id) setState(() => _selectedSetId = null);
      _showToast(_savedLabel);
    } on Object catch (error) {
      if (mounted) _showToast(_problemText(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _confirmRetire(String sheetKey, String confirmKey) {
    final strings = ref.read(uiStringsProvider);
    return showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PtSheet(
        key: Key(sheetKey),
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
                  key: Key(confirmKey),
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
  }

  Future<void> _openValueEditor(OptionSet set, [OptionValue? value]) async {
    final succeeded = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OptionValueEditorSheet(
        initial: value,
        codeLocked: value != null || set.codeLocked,
        onSubmit: (draft) => _saveValue(set, value, draft),
      ),
    );
    if (succeeded == true && mounted) _showToast(_savedLabel);
  }

  Future<void> _saveValue(
    OptionSet set,
    OptionValue? value,
    OptionValueEditDraft draft,
  ) async {
    final actions = ref.read(platformConfigActionsProvider);
    if (value == null) {
      final order = set.values.isEmpty
          ? set.effectiveValuesCount
          : set.values.map((v) => v.sortOrder).reduce((a, b) => a > b ? a : b) +
                1;
      await actions.addOptionValue(set.id, {
        'code': draft.code,
        'label': draft.label,
        'sortOrder': order,
      });
    } else {
      await actions.updateOptionValue(set.id, value.id, {
        'label': draft.label,
        'sortOrder': value.sortOrder,
      });
    }
  }

  Future<void> _retireValue(OptionSet set, OptionValue value) async {
    final confirmed = await _confirmRetire(
      'option-value-retire-sheet',
      'option-value-retire-confirm',
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(platformConfigActionsProvider)
          .retireOptionValue(set.id, value.id);
    } on Object catch (error) {
      if (mounted) _showToast(_problemText(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _activateValue(OptionSet set, OptionValue value) async {
    setState(() => _busy = true);
    try {
      await ref.read(platformConfigActionsProvider).updateOptionValue(
        set.id,
        value.id,
        {'label': value.labelEn, 'status': 'ACTIVE'},
      );
    } on Object catch (error) {
      if (mounted) _showToast(_problemText(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moveValue(OptionSet set, OptionValue value, int delta) async {
    if (_busy) return;
    final ordered = [...set.values]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final index = ordered.indexWhere((v) => v.id == value.id);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= ordered.length) return;
    final moved = ordered.removeAt(index);
    ordered.insert(target, moved);
    setState(() => _busy = true);
    try {
      await ref.read(platformConfigActionsProvider).reorderOptionValues(
        set.id,
        [for (final v in ordered) v.code],
      );
    } on Object catch (error) {
      if (mounted) _showToast(_problemText(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _savedLabel {
    final strings = ref.read(uiStringsProvider);
    return strings(CommonKeys.buttonSave);
  }

  String _problemText(Object error) {
    final strings = ref.read(uiStringsProvider);
    if (error is AppFailure) {
      final detail = (error.detail ?? '').trim();
      if (detail.isNotEmpty) return detail;
      final message = strings.raw(error.messageKey);
      if (message.isNotEmpty) return message;
    }
    return strings(CommonKeys.stateError);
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

  Future<void> _openPhoneSheet(OptionSet set) async {
    if (_phoneSheetOpen) return;
    setState(() {
      _selectedSetId = set.id;
      _phoneSheetOpen = true;
    });
    _replaceUrl(setId: set.id);
    await showPtModal<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OptionSetValuesSheet(
        setId: set.id,
        fallbackSet: set,
        busy: _busy,
        actions: _actionsFor(set),
        onClose: () => Navigator.of(context).pop(),
      ),
    );
    if (!mounted) return;
    setState(() {
      _phoneSheetOpen = false;
      _selectedSetId = null;
    });
    _replaceUrl(setId: null);
  }

  OptionSetActions _actionsFor(OptionSet set) => (
    onEdit: () => _openEdit(set),
    onRetire: () => _retireSet(set),
    onDuplicate: () => _duplicateSet(set),
    onAddValue: () => _openValueEditor(set),
    onEditValue: (value) => _openValueEditor(set, value),
    onRetireValue: (value) => _retireValue(set, value),
    onActivateValue: (value) => _activateValue(set, value),
    onMoveValue: (value, delta) => _moveValue(set, value, delta),
    onTranslations: () =>
        _navigate('/configuration/translations?scope=OPTION_VALUE'),
  );

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final setsAsync = ref.watch(optionSetsProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final languageCode = Localizations.localeOf(context).languageCode;

    final addButton = PtButton(
      key: const Key('option-set-add'),
      label: strings(PlatformAdminKeys.buttonOptionSetAdd),
      icon: Icons.add_rounded,
      onPressed: _busy ? null : _openCreate,
    );

    return PtPageFrame(
      floatingAction: !isDesktop
          ? PtFloatingAction(
              key: const Key('option-set-add'),
              label: strings(PlatformAdminKeys.buttonOptionSetAdd),
              icon: Icons.add_rounded,
              onPressed: _busy ? null : _openCreate,
            )
          : null,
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
                ChecklistPageHeader(
                  title: strings(PlatformAdminKeys.tabChecklistOptionSets),
                  subtitle: strings(PlatformAdminKeys.pageIssueOptionsHelper),
                  primaryAction: isDesktop && _canCreate ? addButton : null,
                ),
                const SizedBox(height: 16),
                const ChecklistTabBar(currentRoute: '/checklist/option-sets'),
                const SizedBox(height: 16),
                OptionSetsFilterBar(
                  query: _query,
                  kind: _kind,
                  status: _status,
                  sort: _sort,
                  searchController: _search,
                  onQueryChanged: (value) {
                    setState(() => _query = value);
                    _replaceUrl(query: value.trim());
                  },
                  onKindChanged: (value) {
                    setState(() => _kind = value);
                    _replaceUrl();
                  },
                  onStatusChanged: (value) {
                    setState(() => _status = value);
                    _replaceUrl();
                  },
                  onSortToggled: () {
                    setState(() {
                      _sort = _sort == OptionSetSort.nameAsc
                          ? OptionSetSort.nameDesc
                          : OptionSetSort.nameAsc;
                    });
                    _replaceUrl();
                  },
                  onClear: _clearFilters,
                ),
                const SizedBox(height: 16),
                setsAsync.when(
                  loading: () => _buildLoading(isDesktop),
                  error: (_, _) => PtError(
                    key: const Key('option-sets-error'),
                    message: strings(CommonKeys.stateError),
                    retryLabel: strings(CommonKeys.buttonRetry),
                    onRetry: () => ref.invalidate(optionSetsProvider),
                  ),
                  data: (loaded) => _buildData(
                    loaded,
                    strings: strings,
                    isDesktop: isDesktop,
                    languageCode: languageCode,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildData(
    List<OptionSet> loaded, {
    required UiStrings strings,
    required bool isDesktop,
    required String languageCode,
  }) {
    if (loaded.isEmpty) {
      return PtEmpty(
        key: const Key('option-sets-empty'),
        icon: Icons.layers_outlined,
        title: strings(CommonKeys.emptyTitle),
        message: strings(PlatformAdminKeys.checklistOptionSetsEmptyBody),
        action: _canCreate
            ? PtButton(
                label: strings(PlatformAdminKeys.buttonOptionSetAdd),
                variant: PtButtonVariant.tonal,
                onPressed: _openCreate,
              )
            : null,
      );
    }
    final filtered = selectOptionSets(
      loaded,
      query: _query,
      kind: _kind,
      status: _status,
      sort: _sort,
    );
    if (filtered.isEmpty) {
      return PtEmpty(
        key: const Key('option-sets-no-results'),
        icon: Icons.search_off_rounded,
        title: strings(CommonKeys.emptySearch),
        message: strings(PlatformAdminKeys.filterOptionSetsSearch),
        action: PtButton(
          key: const Key('option-sets-clear-search'),
          label: strings(PlatformAdminKeys.buttonClearFilters),
          variant: PtButtonVariant.tonal,
          onPressed: _clearFilters,
        ),
      );
    }

    final selected = filtered.firstWhere(
      (set) => set.id == _selectedSetId || set.code == _selectedSetId,
      orElse: () => filtered.first,
    );
    final list = OptionSetsList(
      sets: filtered,
      selectedId: selected.id,
      languageCode: languageCode,
      showSelection: isDesktop,
      onSelect: isDesktop ? _selectSet : _openPhoneSheet,
    );
    if (!isDesktop) return list;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 380, child: list),
        const SizedBox(width: 20),
        Expanded(
          child: OptionSetDetailPane(
            key: Key('option-values-pane-${selected.id}'),
            set: selected,
            busy: _busy,
            actions: _actionsFor(selected),
          ),
        ),
      ],
    );
  }

  Widget _buildLoading(bool isDesktop) {
    if (!isDesktop) {
      return const PtSkeleton(key: Key('option-sets-loading'), height: 280);
    }
    return const Row(
      key: Key('option-sets-loading'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 380, child: PtSkeleton(height: 360)),
        SizedBox(width: 20),
        Expanded(child: PtSkeleton(height: 360)),
      ],
    );
  }
}
