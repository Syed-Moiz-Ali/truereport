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
import '../checklist/checklist_chrome.dart';
import '../checklist/checklist_status.dart';
import 'option_label.dart';

/// Auto-slugs an authored label/name into an uppercase `A-Z0-9_` option code.
String slugOptionCode(String raw) {
  final upper = raw.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), '_');
  final collapsed = upper.replaceAll(RegExp(r'_+'), '_');
  return collapsed.replaceAll(RegExp(r'^_+|_+$'), '');
}

/// The three taxonomy families served by `/checklist/option-sets`.
enum OptionSetTab {
  checklist(
    'checklist',
    PlatformAdminKeys.tabOptionSetsChecklist,
    PlatformAdminKeys.optionSetsChecklistHelper,
    PlatformAdminKeys.filterOptionSetsSearchChecklist,
    PlatformAdminKeys.optionSetsEmptyChecklist,
  ),
  statuses(
    'statuses',
    PlatformAdminKeys.tabOptionSetsStatuses,
    PlatformAdminKeys.optionSetsStatusesHelper,
    PlatformAdminKeys.filterOptionSetsSearchStatuses,
    PlatformAdminKeys.optionSetsEmptyStatuses,
  ),
  enums(
    'enums',
    PlatformAdminKeys.tabOptionSetsEnums,
    PlatformAdminKeys.optionSetsEnumsHelper,
    PlatformAdminKeys.filterOptionSetsSearchEnums,
    PlatformAdminKeys.optionSetsEmptyEnums,
  );

  const OptionSetTab(
    this.slug,
    this.labelKey,
    this.helperKey,
    this.searchKey,
    this.emptyKey,
  );

  final String slug;
  final UiMessageKey labelKey;
  final UiMessageKey helperKey;
  final UiMessageKey searchKey;
  final UiMessageKey emptyKey;

  static OptionSetTab fromSlug(String? slug) {
    final normalized = (slug ?? '').trim().toLowerCase();
    for (final tab in values) {
      if (tab.slug == normalized) return tab;
    }
    return OptionSetTab.checklist;
  }

  OptionSetKind get defaultKind => switch (this) {
    OptionSetTab.checklist => OptionSetKind.checklist,
    OptionSetTab.statuses => OptionSetKind.status,
    OptionSetTab.enums => OptionSetKind.enumeration,
  };
}

/// Sets shown for [tab], sorted by `sortOrder` then `name`.
List<OptionSet> optionSetsForTab(Iterable<OptionSet> sets, OptionSetTab tab) {
  final filtered = <OptionSet>[
    for (final set in sets)
      if (switch (tab) {
        OptionSetTab.checklist => set.isChecklistCatalog,
        OptionSetTab.statuses => set.isStatusCatalog,
        OptionSetTab.enums => set.isEnumCatalog,
      })
        set,
  ];
  filtered.sort((a, b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    if (byOrder != 0) return byOrder;
    return a.nameEn.toLowerCase().compareTo(b.nameEn.toLowerCase());
  });
  return filtered;
}

/// Within-tab search across set identity and embedded values.
List<OptionSet> searchOptionSets(Iterable<OptionSet> sets, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return sets.toList(growable: false);
  bool has(String value) => value.toLowerCase().contains(needle);
  return <OptionSet>[
    for (final set in sets)
      if (has(set.nameEn) ||
          has(set.code) ||
          has(set.domainKey) ||
          set.values.any((v) => has(v.code) || has(v.labelEn)))
        set,
  ];
}

/// Option sets master-detail workspace at `/checklist/option-sets`.
class OptionSetsPage extends ConsumerStatefulWidget {
  const OptionSetsPage({
    super.key,
    this.initialTab,
    this.initialSetId,
    this.initialQuery = '',
  });

  final String? initialTab;
  final String? initialSetId;
  final String initialQuery;

  @override
  ConsumerState<OptionSetsPage> createState() => _OptionSetsPageState();
}

class _OptionSetsPageState extends ConsumerState<OptionSetsPage> {
  late final TextEditingController _search;
  late OptionSetTab _tab;
  String? _selectedSetId;
  String _query = '';
  bool _busy = false;
  bool _phoneSheetOpen = false;

  @override
  void initState() {
    super.initState();
    _tab = OptionSetTab.fromSlug(widget.initialTab);
    _selectedSetId = _cleanParam(widget.initialSetId);
    _query = widget.initialQuery.trim();
    _search = TextEditingController(text: _query);
  }

  @override
  void didUpdateWidget(covariant OptionSetsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      final nextTab = OptionSetTab.fromSlug(widget.initialTab);
      if (nextTab != _tab) {
        _tab = nextTab;
        _selectedSetId = _cleanParam(widget.initialSetId);
        _query = '';
        _search.clear();
      }
    } else if (oldWidget.initialSetId != widget.initialSetId) {
      _selectedSetId = _cleanParam(widget.initialSetId);
    }
    if (oldWidget.initialQuery != widget.initialQuery &&
        widget.initialQuery.trim() != _query) {
      _query = widget.initialQuery.trim();
      _search.text = _query;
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

  String _routeFor({OptionSetTab? tab, String? setId, String? query}) {
    final targetTab = tab ?? _tab;
    final targetSet = setId;
    final targetQuery = query ?? _query;
    final params = <String, String>{
      if (targetTab != OptionSetTab.checklist) 'tab': targetTab.slug,
      if (targetSet != null && targetSet.isNotEmpty) 'set': targetSet,
      if (targetQuery.isNotEmpty) 'q': targetQuery,
    };
    return Uri(
      path: '/checklist/option-sets',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  void _replaceUrl({OptionSetTab? tab, String? setId, String? query}) {
    try {
      context.replace(_routeFor(tab: tab, setId: setId, query: query));
    } catch (_) {}
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  void _selectTab(OptionSetTab next) {
    if (next == _tab) return;
    setState(() {
      _tab = next;
      _selectedSetId = null;
      _query = '';
      _search.clear();
    });
    _replaceUrl(tab: next, setId: null, query: '');
  }

  void _selectSetDesktop(OptionSet set) {
    if (_selectedSetId == set.id) return;
    setState(() => _selectedSetId = set.id);
    _replaceUrl(setId: set.id);
  }

  Future<void> _openPhoneValuesSheet(OptionSet set) async {
    if (_phoneSheetOpen) return;
    setState(() {
      _selectedSetId = set.id;
      _phoneSheetOpen = true;
    });
    _replaceUrl(setId: set.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PhoneValuesSheet(
        setId: set.id,
        fallbackSet: set,
        onAdd: (s) => _openValueEditor(s),
        onEdit: (s, v) => _openValueEditor(s, v),
        onRetire: (s, v) => _retireValue(s, v),
        onActivate: (s, v) => _activateValue(s, v),
        onMove: (s, v, delta) => _moveValue(s, v, delta),
        onTranslations: () =>
            _navigate('/configuration/translations?scope=OPTION_VALUE'),
      ),
    );
    if (!mounted) return;
    setState(() {
      _phoneSheetOpen = false;
      _selectedSetId = null;
    });
    _replaceUrl(setId: null);
  }

  bool _isLockedSet(OptionSet set) =>
      set.codeLocked || backendDefinedEnumCodes.contains(set.code);

  Future<void> _openSetEditor([OptionSet? existing]) async {
    final strings = ref.read(uiStringsProvider);
    final result = await showModalBottomSheet<_SetDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SetEditorSheet(
        initial: existing,
        defaultKind: _tab.defaultKind,
        locked: existing != null && _isLockedSet(existing),
      ),
    );
    if (result == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final actions = ref.read(platformConfigActionsProvider);
      if (existing == null) {
        final created = await actions.createOptionSet({
          'code': result.code,
          'name': result.name,
          'setKind': result.kind.wireName,
          'sortOrder': result.sortOrder,
          'active': result.active,
        });
        if (!mounted) return;
        setState(() => _selectedSetId = created.id);
      } else {
        await actions.updateOptionSet(existing.id, {
          'code': existing.code,
          'name': result.name,
          'sortOrder': result.sortOrder,
          'active': result.active,
        });
      }
      ref.invalidate(optionSetsProvider);
      if (!mounted) return;
      _showToast(strings(CommonKeys.buttonSave));
    } catch (error) {
      if (!mounted) return;
      _showToast(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retireSet(OptionSet set) async {
    final strings = ref.read(uiStringsProvider);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PtSheet(
        key: const Key('option-set-retire-sheet'),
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
                  key: const Key('option-set-retire-confirm'),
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
      await ref.read(platformConfigActionsProvider).retireOptionSet(set.id);
      ref.invalidate(optionSetsProvider);
      if (!mounted) return;
      if (_selectedSetId == set.id) {
        setState(() => _selectedSetId = null);
      }
      _showToast(strings(PlatformAdminKeys.buttonRetire));
    } catch (error) {
      if (!mounted) return;
      _showToast(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openValueEditor(OptionSet set, [OptionValue? value]) async {
    final strings = ref.read(uiStringsProvider);
    final locked = _isLockedSet(set);
    final result = await showModalBottomSheet<_ValueDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ValueEditorSheet(
        initial: value,
        codeLocked: locked || value != null,
        initialOrder: value?.sortOrder ?? set.effectiveValuesCount,
      ),
    );
    if (result == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final actions = ref.read(platformConfigActionsProvider);
      final body = <String, dynamic>{
        'code': result.code,
        'label': result.label,
        'description': result.description,
        'sortOrder': result.order,
        'active': value == null
            ? true
            : value.status.toUpperCase() == 'ACTIVE',
        if (value?.labelKey != null) 'labelKey': value!.labelKey,
        if (value != null && value.translations.isNotEmpty)
          'translations': value.translations,
        if (value != null && value.tone.isNotEmpty) 'tone': value.tone,
        if (value != null && value.icon.isNotEmpty) 'icon': value.icon,
        if (value != null && value.metadataJson.isNotEmpty)
          'metadataJson': value.metadataJson,
      };
      if (value == null) {
        await actions.addOptionValue(set.id, body);
      } else {
        await actions.updateOptionValue(set.id, value.id, body);
      }
      ref.invalidate(optionSetsProvider);
      ref.invalidate(optionSetValuesProvider(set.id));
      if (!mounted) return;
      _showToast(strings(CommonKeys.buttonSave));
    } catch (error) {
      if (!mounted) return;
      _showToast(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retireValue(OptionSet set, OptionValue value) async {
    final strings = ref.read(uiStringsProvider);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PtSheet(
        key: const Key('option-value-retire-sheet'),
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
                  key: const Key('option-value-retire-confirm'),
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
      await ref
          .read(platformConfigActionsProvider)
          .retireOptionValue(set.id, value.id);
      ref.invalidate(optionSetsProvider);
      ref.invalidate(optionSetValuesProvider(set.id));
    } catch (error) {
      if (!mounted) return;
      _showToast(error.toString(), isError: true);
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
        {
          'code': value.code,
          'label': value.labelEn,
          'description': '',
          'sortOrder': value.sortOrder,
          'active': true,
          if (value.labelKey != null) 'labelKey': value.labelKey,
          if (value.translations.isNotEmpty) 'translations': value.translations,
          if (value.tone.isNotEmpty) 'tone': value.tone,
          if (value.icon.isNotEmpty) 'icon': value.icon,
          if (value.metadataJson.isNotEmpty) 'metadataJson': value.metadataJson,
        },
      );
      ref.invalidate(optionSetsProvider);
      ref.invalidate(optionSetValuesProvider(set.id));
    } catch (error) {
      if (!mounted) return;
      _showToast(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moveValue(OptionSet set, OptionValue value, int delta) async {
    if (_busy) return;
    var values = [...set.values];
    if (values.isEmpty && set.valuesCount > 0) {
      try {
        values = [...await ref.read(optionSetValuesProvider(set.id).future)];
      } catch (error) {
        if (!mounted) return;
        _showToast(error.toString(), isError: true);
        return;
      }
    }
    values.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final index = values.indexWhere((v) => v.id == value.id);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= values.length) return;

    setState(() => _busy = true);
    try {
      final other = values[target];
      final actions = ref.read(platformConfigActionsProvider);
      await actions.updateOptionValue(set.id, value.id, {
        'code': value.code,
        'label': value.labelEn,
        'description': '',
        'sortOrder': other.sortOrder,
        'active': value.status.toUpperCase() == 'ACTIVE',
        if (value.labelKey != null) 'labelKey': value.labelKey,
        if (value.translations.isNotEmpty) 'translations': value.translations,
      });
      await actions.updateOptionValue(set.id, other.id, {
        'code': other.code,
        'label': other.labelEn,
        'description': '',
        'sortOrder': value.sortOrder,
        'active': other.status.toUpperCase() == 'ACTIVE',
        if (other.labelKey != null) 'labelKey': other.labelKey,
        if (other.translations.isNotEmpty) 'translations': other.translations,
      });
      ref.invalidate(optionSetsProvider);
      ref.invalidate(optionSetValuesProvider(set.id));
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
    final setsAsync = ref.watch(optionSetsProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final languageCode = Localizations.localeOf(context).languageCode;

    final sets = setsAsync.asData?.value;
    final checklistCount = sets == null
        ? 0
        : optionSetsForTab(sets, OptionSetTab.checklist).length;
    final statusesCount = sets == null
        ? 0
        : optionSetsForTab(sets, OptionSetTab.statuses).length;
    final enumsCount = sets == null
        ? 0
        : optionSetsForTab(sets, OptionSetTab.enums).length;

    final subtitle = sets == null
        ? strings(_tab.helperKey)
        : '$checklistCount ${strings(PlatformAdminKeys.tabOptionSetsChecklist)} · '
              '$statusesCount ${strings(PlatformAdminKeys.tabOptionSetsStatuses)} · '
              '$enumsCount ${strings(PlatformAdminKeys.tabOptionSetsEnums)}';

    final addButton = PtButton(
      key: const Key('option-set-add'),
      label: strings(PlatformAdminKeys.buttonOptionSetAdd),
      icon: Icons.add_rounded,
      onPressed: _busy ? null : () => _openSetEditor(),
    );

    final floatingAction = !isDesktop
        ? PtFloatingAction(
            key: const Key('option-set-add'),
            label: strings(PlatformAdminKeys.buttonOptionSetAdd),
            icon: Icons.add_rounded,
            onPressed: _busy ? null : () => _openSetEditor(),
          )
        : null;

    return PtShell(
      currentRoute: '/checklist/option-sets',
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
                ChecklistPageHeader(
                  title: strings(PlatformAdminKeys.tabChecklistOptionSets),
                  subtitle: subtitle,
                  primaryAction: isDesktop ? addButton : null,
                ),
                const SizedBox(height: 16),
                const ChecklistTabBar(currentRoute: '/checklist/option-sets'),
                const SizedBox(height: 16),
                PtTabBar<OptionSetTab>(
                  key: const Key('option-sets-kind-tabs'),
                  values: OptionSetTab.values,
                  selected: _tab,
                  labelOf: (tab) {
                    final base = strings(tab.labelKey);
                    if (sets == null) return base;
                    final count = optionSetsForTab(sets, tab).length;
                    return '$base ($count)';
                  },
                  onChanged: _selectTab,
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                    width: isDesktop ? 360 : double.infinity,
                    child: PtField(
                      key: const Key('option-sets-search'),
                      label: strings(CommonKeys.filterSearch),
                      controller: _search,
                      hintText: strings(_tab.searchKey),
                      onChanged: (value) {
                        setState(() => _query = value);
                        _replaceUrl(query: value.trim());
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                setsAsync.when(
                  loading: () => _buildLoading(isDesktop),
                  error: (error, _) => PtError(
                    key: const Key('option-sets-error'),
                    message: error.toString(),
                    retryLabel: strings(CommonKeys.buttonRetry),
                    onRetry: () => ref.invalidate(optionSetsProvider),
                  ),
                  data: (loaded) {
                    final tabSets = optionSetsForTab(loaded, _tab);
                    final filtered = searchOptionSets(tabSets, _query);
                    if (tabSets.isEmpty) {
                      return PtEmpty(
                        key: const Key('option-sets-empty-kind'),
                        icon: Icons.layers_outlined,
                        title: strings(_tab.emptyKey),
                        message: strings(_tab.helperKey),
                        action: isDesktop
                            ? PtButton(
                                label: strings(
                                  PlatformAdminKeys.buttonOptionSetAdd,
                                ),
                                variant: PtButtonVariant.tonal,
                                onPressed: () => _openSetEditor(),
                              )
                            : null,
                      );
                    }
                    if (filtered.isEmpty) {
                      return PtEmpty(
                        key: const Key('option-sets-no-results'),
                        icon: Icons.search_off_rounded,
                        title: strings(CommonKeys.emptySearch),
                        message: strings(_tab.helperKey),
                        action: PtButton(
                          key: const Key('option-sets-clear-search'),
                          label: strings(CommonKeys.buttonBack),
                          variant: PtButtonVariant.tonal,
                          onPressed: () {
                            setState(() {
                              _query = '';
                              _search.clear();
                            });
                            _replaceUrl(query: '');
                          },
                        ),
                      );
                    }

                    final selected = filtered.firstWhere(
                      (s) => s.id == _selectedSetId || s.code == _selectedSetId,
                      orElse: () => filtered.first,
                    );

                    final listWidget = _SetsList(
                      sets: filtered,
                      selectedId: selected.id,
                      languageCode: languageCode,
                      isDesktop: isDesktop,
                      isLockedSet: _isLockedSet,
                      onSelect: isDesktop
                          ? _selectSetDesktop
                          : _openPhoneValuesSheet,
                      onEdit: _openSetEditor,
                      onRetire: _retireSet,
                    );

                    if (!isDesktop) return listWidget;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 360, child: listWidget),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _ValuesPane(
                            key: Key('option-values-pane-${selected.id}'),
                            set: selected,
                            busy: _busy,
                            isLocked: _isLockedSet(selected),
                            onAdd: () => _openValueEditor(selected),
                            onEdit: (v) => _openValueEditor(selected, v),
                            onRetire: (v) => _retireValue(selected, v),
                            onActivate: (v) => _activateValue(selected, v),
                            onMove: (v, delta) => _moveValue(selected, v, delta),
                            onTranslations: () => _navigate(
                              '/configuration/translations?scope=OPTION_VALUE',
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildLoading(bool isDesktop) {
    if (!isDesktop) {
      return const PtSkeleton(key: Key('option-sets-loading'), height: 280);
    }
    return const Row(
      key: Key('option-sets-loading'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 360, child: PtSkeleton(height: 360)),
        SizedBox(width: 20),
        Expanded(child: PtSkeleton(height: 360)),
      ],
    );
  }
}

class _SetsList extends ConsumerWidget {
  const _SetsList({
    required this.sets,
    required this.selectedId,
    required this.languageCode,
    required this.isDesktop,
    required this.isLockedSet,
    required this.onSelect,
    required this.onEdit,
    required this.onRetire,
  });

  final List<OptionSet> sets;
  final String selectedId;
  final String languageCode;
  final bool isDesktop;
  final bool Function(OptionSet) isLockedSet;
  final ValueChanged<OptionSet> onSelect;
  final ValueChanged<OptionSet> onEdit;
  final ValueChanged<OptionSet> onRetire;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;

    return PtSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sets.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _buildRow(
              context,
              ref,
              strings,
              type,
              sets[i],
              checklistRecords: checklistRecords,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    WidgetRef ref,
    UiStrings strings,
    PtType type,
    OptionSet set, {
    required Iterable<ReferenceRecord>? checklistRecords,
  }) {
    final selected = isDesktop && set.id == selectedId;
    final locked = isLockedSet(set);
    final title = set.nameFor(languageCode).trim().isNotEmpty
        ? set.nameFor(languageCode).trim()
        : (set.nameEn.trim().isNotEmpty ? set.nameEn.trim() : set.code);
    final kindLabel = switch (set.kind) {
      OptionSetKind.checklist => strings(
        PlatformAdminKeys.tabOptionSetsChecklist,
      ),
      OptionSetKind.status => strings(PlatformAdminKeys.tabOptionSetsStatuses),
      OptionSetKind.enumeration => strings(
        PlatformAdminKeys.tabOptionSetsEnums,
      ),
    };
    final statusTone = ptToneFromString(
      referenceRecordForStatus(checklistRecords, set.status)?.tone,
    );

    return Material(
      key: Key('option-set-row-${set.code}'),
      color: selected ? PtPalette.accentSoft : Colors.transparent,
      child: InkWell(
        onTap: () => onSelect(set),
        child: Padding(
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
                        Text(title, style: type.cardTitle),
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            set.code,
                            style: type.micro.copyWith(color: PtPalette.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!locked) ...[
                    PtIconButton(
                      key: Key('option-set-edit-${set.code}'),
                      icon: Icons.edit_outlined,
                      semanticLabel: strings(CommonKeys.buttonEdit),
                      onPressed: () => onEdit(set),
                    ),
                    PtIconButton(
                      key: Key('option-set-retire-${set.code}'),
                      icon: Icons.block_outlined,
                      semanticLabel: strings(PlatformAdminKeys.buttonRetire),
                      onPressed: () => onRetire(set),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  PtPill(label: kindLabel, tone: PtTone.info, showDot: false),
                  PtPill(
                    label: '${set.effectiveValuesCount}',
                    showDot: false,
                  ),
                  PtPill(
                    label: checklistStatusLabel(ref, set.status),
                    tone: statusTone,
                  ),
                  if (locked)
                    PtPill(
                      label: strings(
                        PlatformAdminKeys.optionSetsBackendDefinedBadge,
                      ),
                      tone: PtTone.info,
                      showDot: false,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ValuesPane extends ConsumerWidget {
  const _ValuesPane({
    super.key,
    required this.set,
    required this.busy,
    required this.isLocked,
    required this.onAdd,
    required this.onEdit,
    required this.onRetire,
    required this.onActivate,
    required this.onMove,
    required this.onTranslations,
  });

  final OptionSet set;
  final bool busy;
  final bool isLocked;
  final VoidCallback onAdd;
  final ValueChanged<OptionValue> onEdit;
  final ValueChanged<OptionValue> onRetire;
  final ValueChanged<OptionValue> onActivate;
  final void Function(OptionValue, int) onMove;
  final VoidCallback onTranslations;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final languageCode = Localizations.localeOf(context).languageCode;
    final canMutateValues = set.isChecklistCatalog && !isLocked;
    final needsFetch = set.values.isEmpty && set.valuesCount > 0;
    final setTitle = set.nameFor(languageCode).trim().isNotEmpty
        ? set.nameFor(languageCode).trim()
        : (set.nameEn.trim().isNotEmpty ? set.nameEn.trim() : set.code);

    return PtSurface(
      padding: const EdgeInsets.all(20),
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
                    Text(setTitle, style: type.panelTitle),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PtButton(
                    key: const Key('option-set-translations'),
                    label: strings(PlatformAdminKeys.pageTranslationReviewTitle),
                    variant: PtButtonVariant.tonal,
                    onPressed: onTranslations,
                  ),
                  if (canMutateValues)
                    PtButton(
                      key: const Key('option-value-add'),
                      label: strings(PlatformAdminKeys.buttonOptionValueAdd),
                      icon: Icons.add_rounded,
                      variant: PtButtonVariant.tonal,
                      onPressed: busy ? null : onAdd,
                    ),
                ],
              ),
            ],
          ),
          if (isLocked) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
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
            const SizedBox(height: 8),
            PtBanner(
              tone: PtTone.info,
              message: strings(
                PlatformAdminKeys.optionSetsBackendDefinedHelper,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (needsFetch)
            ref
                .watch(optionSetValuesProvider(set.id))
                .when(
                  loading: () => const PtSkeleton(height: 180),
                  error: (error, _) => PtError(
                    message: error.toString(),
                    retryLabel: strings(CommonKeys.buttonRetry),
                    onRetry: () =>
                        ref.invalidate(optionSetValuesProvider(set.id)),
                  ),
                  data: (values) => _buildValuesList(
                    context,
                    ref,
                    strings,
                    type,
                    values,
                    canMutateValues: canMutateValues,
                  ),
                )
          else
            _buildValuesList(
              context,
              ref,
              strings,
              type,
              set.values,
              canMutateValues: canMutateValues,
            ),
        ],
      ),
    );
  }

  Widget _buildValuesList(
    BuildContext context,
    WidgetRef ref,
    UiStrings strings,
    PtType type,
    List<OptionValue> values, {
    required bool canMutateValues,
  }) {
    final ordered = [...values]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    if (ordered.isEmpty) {
      return PtEmpty(
        key: const Key('option-values-empty'),
        icon: Icons.list_alt_rounded,
        title: strings(CommonKeys.emptyTitle),
        message: strings(PlatformAdminKeys.checklistOptionSetsEmptyValues),
        action: canMutateValues
            ? PtButton(
                label: strings(PlatformAdminKeys.buttonOptionValueAdd),
                variant: PtButtonVariant.tonal,
                onPressed: onAdd,
              )
            : null,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings(PlatformAdminKeys.sectionOptionSetValues),
                style: type.meta,
              ),
            ),
            Text('${ordered.length}', style: type.number),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < ordered.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          _buildValueRow(
            context,
            ref,
            strings,
            type,
            ordered[i],
            canMoveUp: i > 0,
            canMoveDown: i < ordered.length - 1,
            canRetire: canMutateValues,
          ),
        ],
      ],
    );
  }

  Widget _buildValueRow(
    BuildContext context,
    WidgetRef ref,
    UiStrings strings,
    PtType type,
    OptionValue value, {
    required bool canMoveUp,
    required bool canMoveDown,
    required bool canRetire,
  }) {
    final active = value.status.toUpperCase() == 'ACTIVE';
    final label = optionValueLabel(strings, value);
    final checklistRecords = ref.watch(statusesProvider('checklist')).value;
    final statusTone = ptToneFromString(
      referenceRecordForStatus(checklistRecords, value.status)?.tone,
    );

    return Padding(
      key: Key('option-value-row-${value.code}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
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
                    Text(label, style: type.cardTitle),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        value.code,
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
                    key: Key('option-value-move-up-${value.code}'),
                    icon: Icons.arrow_upward_rounded,
                    semanticLabel: strings(CommonKeys.buttonMoveUp),
                    onPressed: !busy && canMoveUp
                        ? () => onMove(value, -1)
                        : null,
                  ),
                  PtIconButton(
                    key: Key('option-value-move-down-${value.code}'),
                    icon: Icons.arrow_downward_rounded,
                    semanticLabel: strings(CommonKeys.buttonMoveDown),
                    onPressed: !busy && canMoveDown
                        ? () => onMove(value, 1)
                        : null,
                  ),
                  PtIconButton(
                    key: Key('option-value-edit-${value.code}'),
                    icon: Icons.edit_outlined,
                    semanticLabel: strings(CommonKeys.buttonEdit),
                    onPressed: busy ? null : () => onEdit(value),
                  ),
                  if (canRetire)
                    PtIconButton(
                      key: Key(
                        active
                            ? 'option-value-retire-${value.code}'
                            : 'option-value-activate-${value.code}',
                      ),
                      icon: active
                          ? Icons.block_outlined
                          : Icons.check_circle_outlined,
                      semanticLabel: strings(
                        active
                            ? PlatformAdminKeys.buttonRetire
                            : PlatformAdminKeys.buttonContentActivate,
                      ),
                      onPressed: busy
                          ? null
                          : () => active ? onRetire(value) : onActivate(value),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PtPill(
                label: checklistStatusLabel(ref, value.status),
                tone: statusTone,
              ),
              if (value.tone.isNotEmpty)
                PtPill(
                  label: _toneLabel(strings, value.tone),
                  tone: _ptTone(value.tone),
                  showDot: false,
                ),
              if (value.icon.isNotEmpty)
                Tooltip(
                  message: value.icon,
                  child: Icon(
                    _catalogIcon(value.icon),
                    size: 16,
                    color: PtPalette.muted,
                  ),
                ),
              InkWell(
                key: Key('option-value-translations-${value.code}'),
                onTap: onTranslations,
                borderRadius: BorderRadius.circular(PtShape.pill),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    strings(PlatformAdminKeys.pageTranslationReviewTitle),
                    style: type.meta.copyWith(color: PtPalette.accent),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhoneValuesSheet extends ConsumerWidget {
  const _PhoneValuesSheet({
    required this.setId,
    required this.fallbackSet,
    required this.onAdd,
    required this.onEdit,
    required this.onRetire,
    required this.onActivate,
    required this.onMove,
    required this.onTranslations,
  });

  final String setId;
  final OptionSet fallbackSet;
  final Future<void> Function(OptionSet) onAdd;
  final Future<void> Function(OptionSet, OptionValue) onEdit;
  final Future<void> Function(OptionSet, OptionValue) onRetire;
  final Future<void> Function(OptionSet, OptionValue) onActivate;
  final Future<void> Function(OptionSet, OptionValue, int) onMove;
  final VoidCallback onTranslations;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final sets = ref.watch(optionSetsProvider).asData?.value;
    final currentSet =
        sets?.where((s) => s.id == setId).firstOrNull ?? fallbackSet;
    final isLocked =
        currentSet.codeLocked ||
        backendDefinedEnumCodes.contains(currentSet.code);

    return PtSheet(
      key: const Key('option-set-values-sheet'),
      title: currentSet.nameEn.isNotEmpty ? currentSet.nameEn : currentSet.code,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ValuesPane(
                set: currentSet,
                busy: false,
                isLocked: isLocked,
                onAdd: () => onAdd(currentSet),
                onEdit: (v) => onEdit(currentSet, v),
                onRetire: (v) => onRetire(currentSet, v),
                onActivate: (v) => onActivate(currentSet, v),
                onMove: (v, delta) => onMove(currentSet, v, delta),
                onTranslations: onTranslations,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: PtButton(
                  key: const Key('option-set-sheet-back'),
                  label: strings(CommonKeys.buttonBack),
                  variant: PtButtonVariant.tonal,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetDraft {
  const _SetDraft({
    required this.name,
    required this.code,
    required this.kind,
    required this.sortOrder,
    required this.active,
  });

  final String name;
  final String code;
  final OptionSetKind kind;
  final int sortOrder;
  final bool active;
}

class _SetEditorSheet extends ConsumerStatefulWidget {
  const _SetEditorSheet({
    required this.initial,
    required this.defaultKind,
    required this.locked,
  });

  final OptionSet? initial;
  final OptionSetKind defaultKind;
  final bool locked;

  @override
  ConsumerState<_SetEditorSheet> createState() => _SetEditorSheetState();
}

class _SetEditorSheetState extends ConsumerState<_SetEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _sortOrder;
  final _nameFocus = FocusNode();
  late OptionSetKind _kind;
  late bool _active;
  String? _nameError;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.nameEn ?? '');
    _sortOrder = TextEditingController(
      text: (initial?.sortOrder ?? 0).toString(),
    );
    _kind = initial?.kind ?? widget.defaultKind;
    _active = initial == null
        ? true
        : initial.status.toUpperCase() == 'ACTIVE';
  }

  @override
  void dispose() {
    _name.dispose();
    _sortOrder.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  String get _effectiveCode =>
      _isEditing ? widget.initial!.code : slugOptionCode(_name.text);

  void _submit(UiStrings strings) {
    final name = _name.text.trim();
    final code = _effectiveCode;
    if (name.isEmpty || code.isEmpty) {
      setState(() => _nameError = strings(CommonKeys.validationRequired));
      _nameFocus.requestFocus();
      return;
    }
    Navigator.of(context).pop(
      _SetDraft(
        name: name,
        code: code,
        kind: _kind,
        sortOrder: int.tryParse(_sortOrder.text.trim()) ?? 0,
        active: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;

    return PtSheet(
      key: const Key('option-set-editor-sheet'),
      title: _isEditing
          ? strings(CommonKeys.buttonEdit)
          : strings(PlatformAdminKeys.buttonOptionSetAdd),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtField(
            key: const Key('option-set-name'),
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
                  key: const Key('option-set-code'),
                  style: type.meta.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (!_isEditing) ...[
            const SizedBox(height: 14),
            Text(
              strings(PlatformAdminKeys.tabChecklistOptionSets),
              style: type.meta.copyWith(color: PtPalette.ink),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<OptionSetKind>(
              key: const Key('option-set-kind'),
              initialValue: _kind,
              isExpanded: true,
              style: type.body,
              decoration: InputDecoration(
                filled: true,
                fillColor: PtPalette.card,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: PtPalette.border),
                ),
              ),
              items: [
                for (final k in OptionSetKind.values)
                  DropdownMenuItem<OptionSetKind>(
                    value: k,
                    child: Text(switch (k) {
                      OptionSetKind.checklist => strings(
                        PlatformAdminKeys.tabOptionSetsChecklist,
                      ),
                      OptionSetKind.status => strings(
                        PlatformAdminKeys.tabOptionSetsStatuses,
                      ),
                      OptionSetKind.enumeration => strings(
                        PlatformAdminKeys.tabOptionSetsEnums,
                      ),
                    }),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _kind = v);
              },
            ),
          ],
          const SizedBox(height: 14),
          PtField(
            key: const Key('option-set-sort-order'),
            label: strings(PlatformAdminKeys.fieldCategoryOrder),
            controller: _sortOrder,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PtButton(
                label: strings(CommonKeys.buttonCancel),
                variant: PtButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 8),
              PtButton(
                key: const Key('option-set-editor-save'),
                label: strings(CommonKeys.buttonSave),
                onPressed: () => _submit(strings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ValueDraft {
  const _ValueDraft({
    required this.code,
    required this.label,
    required this.description,
    required this.order,
  });

  final String code;
  final String label;
  final String description;
  final int order;
}

class _ValueEditorSheet extends ConsumerStatefulWidget {
  const _ValueEditorSheet({
    required this.initial,
    required this.codeLocked,
    required this.initialOrder,
  });

  final OptionValue? initial;
  final bool codeLocked;
  final int initialOrder;

  @override
  ConsumerState<_ValueEditorSheet> createState() => _ValueEditorSheetState();
}

class _ValueEditorSheetState extends ConsumerState<_ValueEditorSheet> {
  late final TextEditingController _label;
  late final TextEditingController _description;
  late final TextEditingController _order;
  final _labelFocus = FocusNode();
  String? _labelError;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.initial?.labelEn ?? '');
    _description = TextEditingController();
    _order = TextEditingController(text: widget.initialOrder.toString());
  }

  @override
  void dispose() {
    _label.dispose();
    _description.dispose();
    _order.dispose();
    _labelFocus.dispose();
    super.dispose();
  }

  String get _effectiveCode => widget.codeLocked && widget.initial != null
      ? widget.initial!.code
      : slugOptionCode(_label.text);

  void _submit(UiStrings strings) {
    final label = _label.text.trim();
    final code = _effectiveCode;
    if (label.isEmpty || code.isEmpty) {
      setState(() => _labelError = strings(CommonKeys.validationRequired));
      _labelFocus.requestFocus();
      return;
    }
    Navigator.of(context).pop(
      _ValueDraft(
        code: code,
        label: label,
        description: _description.text.trim(),
        order: int.tryParse(_order.text.trim()) ?? widget.initialOrder,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;

    return PtSheet(
      key: const Key('option-value-editor-sheet'),
      title: _isEditing
          ? strings(PlatformAdminKeys.buttonOptionValueEdit)
          : strings(PlatformAdminKeys.buttonOptionValueAdd),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtField(
            key: const Key('option-value-label'),
            label: '${strings(PlatformAdminKeys.fieldOptionValueLabel)} *',
            controller: _label,
            focusNode: _labelFocus,
            errorText: _labelError,
            onChanged: (_) => setState(() => _labelError = null),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  strings(PlatformAdminKeys.fieldOptionValueCode),
                  style: type.meta,
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  _effectiveCode.isEmpty ? '—' : _effectiveCode,
                  key: const Key('option-value-code'),
                  style: type.meta.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (widget.codeLocked) ...[
            const SizedBox(height: 4),
            Text(
              strings(PlatformAdminKeys.optionSetsCodeImmutable),
              style: type.micro.copyWith(color: PtPalette.muted),
            ),
          ],
          const SizedBox(height: 14),
          PtField(
            key: const Key('option-value-description'),
            label: strings(PlatformAdminKeys.fieldOptionValueDescription),
            controller: _description,
          ),
          const SizedBox(height: 14),
          PtField(
            key: const Key('option-value-order'),
            label: strings(PlatformAdminKeys.fieldCategoryOrder),
            controller: _order,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PtButton(
                label: strings(CommonKeys.buttonCancel),
                variant: PtButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 8),
              PtButton(
                key: const Key('option-value-editor-save'),
                label: strings(CommonKeys.buttonSave),
                onPressed: () => _submit(strings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _toneLabel(UiStrings strings, String raw) =>
    strings(switch (raw.trim().toLowerCase()) {
      'success' || 'good' || 'positive' =>
        PlatformAdminKeys.referenceToneSuccess,
      'warning' || 'warn' || 'attention' =>
        PlatformAdminKeys.referenceToneWarning,
      'danger' || 'error' || 'critical' =>
        PlatformAdminKeys.referenceToneDanger,
      'info' => PlatformAdminKeys.referenceToneInfo,
      _ => PlatformAdminKeys.referenceToneNeutral,
    });

PtTone _ptTone(String raw) => switch (raw.trim().toLowerCase()) {
  'success' || 'good' || 'positive' => PtTone.success,
  'warning' || 'warn' || 'attention' => PtTone.warning,
  'danger' || 'error' || 'critical' => PtTone.danger,
  'info' => PtTone.info,
  _ => PtTone.neutral,
};

IconData _catalogIcon(String raw) => switch (raw.trim().toLowerCase()) {
  'check' || 'check_circle' || 'done' => Icons.check_circle_outline,
  'warning' || 'alert' || 'alert_circle' => Icons.warning_amber_rounded,
  'block' || 'cancel' || 'error' => Icons.block_outlined,
  'clock' || 'pending' || 'schedule' => Icons.schedule_rounded,
  'info' => Icons.info_outline_rounded,
  'flag' => Icons.flag_outlined,
  'star' => Icons.star_outline_rounded,
  _ => Icons.circle_outlined,
};
