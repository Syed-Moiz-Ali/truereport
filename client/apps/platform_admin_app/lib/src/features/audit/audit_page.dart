import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' as intl;
import 'package:l10n/l10n.dart';

import '../../download_file_stub.dart'
    if (dart.library.html) '../../download_file_web.dart';
import '../../platform_catalogue_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import '../workshops/workshop_activity.dart';

const String _emptyMark = '—';

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _displayDate(String iso, String localeName) {
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  try {
    return intl.DateFormat.yMMMd(localeName).format(parsed);
  } on Exception {
    return intl.DateFormat.yMMMd('en').format(parsed);
  }
}

DateTime? _parseAuditTime(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final hasOffset = RegExp(r'([zZ]|[+-]\d{2}:?\d{2})$').hasMatch(text);
  try {
    return DateTime.parse(hasOffset ? text : '${text}Z')
        .toUtc()
        .add(const Duration(hours: 4));
  } on FormatException {
    return null;
  }
}

String _auditTimeLabel(String raw, String localeName) {
  final parsed = _parseAuditTime(raw);
  if (parsed == null) return _emptyMark;
  final locale = localeName.trim().isEmpty ? 'en' : localeName.trim();
  try {
    return intl.DateFormat.yMMMd(locale).add_Hm().format(parsed);
  } on Exception {
    return intl.DateFormat.yMMMd('en').add_Hm().format(parsed);
  }
}

String _shortId(String id) => id.length > 8 ? id.substring(0, 8) : id;

String _cleanParam(String? raw) {
  final trimmed = (raw ?? '').trim();
  return trimmed;
}

String _sortFromParam(String? raw) {
  final normalized = (raw ?? '').trim();
  return normalized == 'occurredAt,asc' ? normalized : 'occurredAt,desc';
}

int _pageFromParam(String? raw) {
  final parsed = int.tryParse((raw ?? '').trim());
  return parsed == null || parsed < 0 ? 0 : parsed;
}

bool _rangeInvalid(String from, String to) =>
    from.isNotEmpty && to.isNotEmpty && to.compareTo(from) < 0;

/// Audit log at `/audit-log`, rebuilt in the Control Room kit.
///
/// URL-backed (`?q=&action=&entity=&role=&from=&to=&sort=&page=`). Filter
/// options come from one unfiltered page (`auditFilterOptionsProvider`) and
/// never shrink as filters apply; unknown values fall back to All. No
/// free-text action/entity/actor/date fields — selects and date pickers
/// only; the global search stays free text.
class AuditLogPage extends ConsumerStatefulWidget {
  const AuditLogPage({
    super.key,
    this.initialQuery,
    this.initialAction,
    this.initialEntity,
    this.initialRole,
    this.initialFrom,
    this.initialTo,
    this.initialSort,
    this.initialPage,
  });

  final String? initialQuery;
  final String? initialAction;
  final String? initialEntity;
  final String? initialRole;
  final String? initialFrom;
  final String? initialTo;
  final String? initialSort;
  final String? initialPage;

  @override
  ConsumerState<AuditLogPage> createState() => _AuditLogPageState();
}

class _AuditLogPageState extends ConsumerState<AuditLogPage> {
  late final TextEditingController _searchController;
  Timer? _debounce;
  late AuditQuery _query;
  AuditQuery _effectiveQuery = const AuditQuery();
  bool _exporting = false;
  bool _dateError = false;
  int _lastTotal = 0;
  final Set<String> _reconciledKeys = <String>{};

  @override
  void initState() {
    super.initState();
    _query = AuditQuery(
      action: _cleanParam(widget.initialAction),
      entityType: _cleanParam(widget.initialEntity),
      actor: _cleanParam(widget.initialRole),
      dateFrom: _cleanParam(widget.initialFrom),
      dateTo: _cleanParam(widget.initialTo),
      search: _cleanParam(widget.initialQuery),
      sort: _sortFromParam(widget.initialSort),
      page: _pageFromParam(widget.initialPage),
    );
    _effectiveQuery = _query;
    _searchController = TextEditingController(text: _query.search)
      ..addListener(_onSearchTextChanged);
  }

  @override
  void didUpdateWidget(covariant AuditLogPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    var next = _query;
    var changed = false;
    // Per-field URL sync (external delivery: deep link, back/forward).
    if (_cleanParam(widget.initialAction) !=
        _cleanParam(oldWidget.initialAction)) {
      next = next.copyWith(action: _cleanParam(widget.initialAction));
      changed = true;
    }
    if (_cleanParam(widget.initialEntity) !=
        _cleanParam(oldWidget.initialEntity)) {
      next = next.copyWith(entityType: _cleanParam(widget.initialEntity));
      changed = true;
    }
    if (_cleanParam(widget.initialRole) != _cleanParam(oldWidget.initialRole)) {
      next = next.copyWith(actor: _cleanParam(widget.initialRole));
      changed = true;
    }
    if (_cleanParam(widget.initialFrom) != _cleanParam(oldWidget.initialFrom)) {
      next = next.copyWith(dateFrom: _cleanParam(widget.initialFrom));
      changed = true;
    }
    if (_cleanParam(widget.initialTo) != _cleanParam(oldWidget.initialTo)) {
      next = next.copyWith(dateTo: _cleanParam(widget.initialTo));
      changed = true;
    }
    if (_sortFromParam(widget.initialSort) !=
        _sortFromParam(oldWidget.initialSort)) {
      next = next.copyWith(sort: _sortFromParam(widget.initialSort));
      changed = true;
    }
    if (_pageFromParam(widget.initialPage) !=
        _pageFromParam(oldWidget.initialPage)) {
      next = next.copyWith(page: _pageFromParam(widget.initialPage));
      changed = true;
    }
    final nextSearch = _cleanParam(widget.initialQuery);
    if (nextSearch != _cleanParam(oldWidget.initialQuery)) {
      next = next.copyWith(search: nextSearch);
      changed = true;
      if (_searchController.text != nextSearch) {
        _searchController.text = nextSearch;
      }
    }
    if (changed) _query = next;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchTextChanged() {
    if (mounted) setState(() {});
    _debounce?.cancel();
    final value = _searchController.text.trim();
    if (value == _query.search) return;
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _applyQuery(_query.copyWith(search: value));
    });
  }

  void _replaceUrl() {
    final params = <String, String>{
      if (_query.search.isNotEmpty) 'q': _query.search,
      if (_query.action.isNotEmpty) 'action': _query.action,
      if (_query.entityType.isNotEmpty) 'entity': _query.entityType,
      if (_query.actor.isNotEmpty) 'role': _query.actor,
      if (_query.dateFrom.isNotEmpty) 'from': _query.dateFrom,
      if (_query.dateTo.isNotEmpty) 'to': _query.dateTo,
      if (_query.sort != 'occurredAt,desc') 'sort': _query.sort,
      if (_query.page > 0) 'page': '${_query.page}',
    };
    final target = Uri(
      path: '/audit-log',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
    try {
      context.replace(target);
    } catch (_) {}
  }

  /// Applies [next] (page reset unless [resetPage] is false). Invalid date
  /// ranges are rejected inline instead of silently querying nothing.
  bool _applyQuery(AuditQuery next, {bool resetPage = true}) {
    final candidate = resetPage ? next.copyWith(page: 0) : next;
    if (_rangeInvalid(candidate.dateFrom, candidate.dateTo)) {
      setState(() => _dateError = true);
      return false;
    }
    setState(() {
      _query = candidate;
      _dateError = false;
    });
    _replaceUrl();
    return true;
  }

  void _clearAll() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() => _query = const AuditQuery());
    _replaceUrl();
  }

  AuditQuery _sanitize(AuditQuery query, AuditFilterOptions? options) {
    var next = query;
    if (options != null) {
      if (next.action.isNotEmpty && !options.actions.contains(next.action)) {
        next = next.copyWith(action: '');
      }
      if (next.entityType.isNotEmpty &&
          !options.entityTypes.contains(next.entityType)) {
        next = next.copyWith(entityType: '');
      }
      if (next.actor.isNotEmpty && !options.actorRoles.contains(next.actor)) {
        next = next.copyWith(actor: '');
      }
    }
    if (_rangeInvalid(next.dateFrom, next.dateTo)) {
      next = next.copyWith(dateTo: '');
    }
    return next;
  }

  void _scheduleReconcile(AuditQuery effective) {
    final key = '${effective.hashCode}|${_query.hashCode}';
    if (!_reconciledKeys.add(key)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _query = effective;
        _dateError = false;
      });
      _replaceUrl();
    });
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: error ? PtPalette.danger : PtPalette.accent,
        content: Text(
          message,
          style: const TextStyle(color: PtPalette.onAccent),
        ),
      ),
    );
  }

  Future<void> _export(String format) async {
    if (_exporting) return;
    final strings = ref.read(uiStringsProvider);
    if (_lastTotal <= 0) {
      _toast(strings(PlatformAdminKeys.auditExportEmpty));
      return;
    }
    setState(() => _exporting = true);
    try {
      final query = _effectiveQuery;
      final bytes = await ref
          .read(platformConfigApiProvider)
          .exportAuditEvents(
            format: format,
            action: query.action,
            entityType: query.entityType,
            actor: query.actor,
            dateFrom: query.dateFrom,
            dateTo: query.dateTo,
            search: query.search,
            sort: query.sort,
          );
      downloadBytes('audit-events.$format', bytes);
      if (!mounted) return;
      _toast(
        strings(PlatformAdminKeys.auditExportedToast, <String, Object?>{
          'filename': 'audit-events.$format',
        }),
      );
    } on Object {
      if (!mounted) return;
      _toast(strings(CommonKeys.errorGeneric), error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _showExportSheet(UiStrings strings) async {
    final format = await showPtModal<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: PtSheet(
            title: strings(PlatformAdminKeys.auditExportButton),
            trailing: PtIconButton(
              icon: Icons.close_rounded,
              semanticLabel: strings(CommonKeys.buttonClose),
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ExportOptionRow(
                  rowKey: const Key('audit-export-csv'),
                  label: strings(PlatformAdminKeys.buttonAuditExportCsv),
                  icon: Icons.table_view_rounded,
                  onTap: () => Navigator.of(sheetContext).pop('csv'),
                ),
                const Divider(height: 1, color: PtPalette.border),
                _ExportOptionRow(
                  rowKey: const Key('audit-export-json'),
                  label: strings(PlatformAdminKeys.buttonAuditExportJson),
                  icon: Icons.data_object_rounded,
                  onTap: () => Navigator.of(sheetContext).pop('json'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (format != null && mounted) await _export(format);
  }

  Future<void> _showFiltersSheet(
    UiStrings strings,
    AuditFilterOptions? options,
  ) async {
    final result = await showPtModal<AuditQuery>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
          ),
          child: _AuditFiltersSheetContent(
            strings: strings,
            options: options,
            initial: _effectiveQuery,
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    _applyQuery(result);
  }

  void _openDetail(PlatformAuditEvent event, UiStrings strings) {
    final localeName = Localizations.localeOf(context).toString();
    showPtModal<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
          ),
          child: _AuditDetailSheet(
            strings: strings,
            event: event,
            localeName: localeName,
          ),
        ),
      ),
    );
  }

  int _activeFilterCount(AuditQuery query) =>
      (query.action.isNotEmpty ? 1 : 0) +
      (query.entityType.isNotEmpty ? 1 : 0) +
      (query.actor.isNotEmpty ? 1 : 0) +
      (query.dateFrom.isNotEmpty ? 1 : 0) +
      (query.dateTo.isNotEmpty ? 1 : 0) +
      (query.sort != 'occurredAt,desc' ? 1 : 0);

  bool get _hasAnyFilter {
    final q = _effectiveQuery;
    return q.search.isNotEmpty ||
        q.action.isNotEmpty ||
        q.entityType.isNotEmpty ||
        q.actor.isNotEmpty ||
        q.dateFrom.isNotEmpty ||
        q.dateTo.isNotEmpty ||
        q.sort != 'occurredAt,desc';
  }

  InputDecoration _fieldDecoration({
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: PtPalette.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PtShape.field),
        borderSide: const BorderSide(color: PtPalette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PtShape.field),
        borderSide: const BorderSide(color: PtPalette.focus, width: 2),
      ),
    );
  }

  Widget _searchField(UiStrings strings) {
    final type = context.ptType;
    return SizedBox(
      height: 48,
      child: TextField(
        key: const Key('audit-search'),
        controller: _searchController,
        style: type.body,
        textInputAction: TextInputAction.search,
        onSubmitted: (value) {
          _debounce?.cancel();
          _applyQuery(_query.copyWith(search: value.trim()));
        },
        decoration: _fieldDecoration(
          hintText: strings(PlatformAdminKeys.filterAuditSearch),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: PtPalette.muted,
          ),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : PtIconButton(
                  key: const Key('audit-search-clear'),
                  icon: Icons.close_rounded,
                  semanticLabel: strings(PlatformAdminKeys.buttonClearFilters),
                  onPressed: () {
                    _debounce?.cancel();
                    _searchController.clear();
                    _applyQuery(_query.copyWith(search: ''));
                  },
                ),
        ),
      ),
    );
  }

  Widget _sortField(UiStrings strings, AuditQuery effective) {
    return SizedBox(
      key: ValueKey('audit-sort-field-${effective.sort}'),
      height: 48,
      child: DropdownButtonFormField<String>(
        key: const Key('audit-sort'),
        initialValue: effective.sort,
        isExpanded: true,
        style: context.ptType.body,
        icon: const Icon(
          Icons.expand_more_rounded,
          size: 20,
          color: PtPalette.muted,
        ),
        decoration: _fieldDecoration(),
        items: <DropdownMenuItem<String>>[
          DropdownMenuItem<String>(
            value: 'occurredAt,desc',
            child: Text(strings(PlatformAdminKeys.filterAuditNewestFirst)),
          ),
          DropdownMenuItem<String>(
            value: 'occurredAt,asc',
            child: Text(strings(PlatformAdminKeys.filterAuditOldestFirst)),
          ),
        ],
        onChanged: (value) {
          if (value != null) _applyQuery(_effectiveQuery.copyWith(sort: value));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= PtBreakpoints.tablet;
    final localeName = Localizations.localeOf(context).toString();

    final options = ref.watch(auditFilterOptionsProvider).asData?.value;
    final effective = _sanitize(_query, options);
    _effectiveQuery = effective;
    if (effective != _query) _scheduleReconcile(effective);
    final pageAsync = ref.watch(auditEventsPageProvider(effective));
    final pageData = pageAsync.asData?.value;
    if (pageData != null) _lastTotal = pageData.total;

    final subtitle = pageData == null
        ? ''
        : strings(PlatformAdminKeys.auditTotalEvents, <String, Object?>{
            'count': pageData.total,
          });

    final exportTrigger = PopupMenuButton<String>(
      key: const Key('audit-export'),
      enabled: !_exporting,
      tooltip: strings(PlatformAdminKeys.auditExportButton),
      color: PtPalette.card,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: PtPalette.ink.withValues(alpha: 0.14),
      padding: EdgeInsets.zero,
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
      constraints: const BoxConstraints(minWidth: 180),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: PtPalette.border),
      ),
      onSelected: _export,
      itemBuilder: (menuContext) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          key: const Key('audit-export-csv'),
          value: 'csv',
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              const Icon(
                Icons.table_view_rounded,
                size: 18,
                color: PtPalette.muted,
              ),
              const SizedBox(width: 10),
              Text(
                strings(PlatformAdminKeys.buttonAuditExportCsv),
                style: type.body,
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          key: const Key('audit-export-json'),
          value: 'json',
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              const Icon(
                Icons.data_object_rounded,
                size: 18,
                color: PtPalette.muted,
              ),
              const SizedBox(width: 10),
              Text(
                strings(PlatformAdminKeys.buttonAuditExportJson),
                style: type.body,
              ),
            ],
          ),
        ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 44),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: _exporting
              ? PtPalette.accent.withValues(alpha: 0.6)
              : PtPalette.accent,
          borderRadius: BorderRadius.circular(PtShape.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_exporting) ...[
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(PtPalette.onAccent),
                ),
              ),
              const SizedBox(width: 8),
            ] else ...[
              const Icon(
                Icons.download_rounded,
                size: 18,
                color: PtPalette.onAccent,
              ),
              const SizedBox(width: 8),
            ],
            Text(
              strings(PlatformAdminKeys.auditExportButton),
              style: type.body.copyWith(
                color: PtPalette.onAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Icon(
              Icons.arrow_drop_down_rounded,
              size: 18,
              color: PtPalette.onAccent,
            ),
          ],
        ),
      ),
    );

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings(PlatformAdminKeys.pageAuditTitle), style: type.page),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          PtLiveCounter(
            key: const Key('audit-total-events'),
            label: subtitle,
            value: '',
            child: Text(subtitle, style: type.meta),
          ),
        ],
      ],
    );

    final Widget header;
    if (isDesktop) {
      header = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: titleBlock),
          const SizedBox(width: 16),
          exportTrigger,
        ],
      );
    } else {
      header = titleBlock;
    }

    final Widget filters;
    if (isDesktop) {
      filters = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: _searchField(strings)),
              const SizedBox(width: 12),
              SizedBox(width: 210, child: _sortField(strings, effective)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              _FilterSelect(
                label: strings(PlatformAdminKeys.filterAuditAction),
                fieldKey: const Key('audit-filter-action'),
                value: effective.action,
                options: options?.actions ?? const <String>[],
                allLabel: strings(PlatformAdminKeys.auditAllActions),
                labelOf: (code) => auditActionLabel(strings, code),
                onChanged: (value) =>
                    _applyQuery(effective.copyWith(action: value)),
              ),
              _FilterSelect(
                label: strings(PlatformAdminKeys.filterAuditEntityType),
                fieldKey: const Key('audit-filter-entity'),
                value: effective.entityType,
                options: options?.entityTypes ?? const <String>[],
                allLabel: strings(PlatformAdminKeys.auditAllTypes),
                labelOf: (code) => auditEntityLabel(strings, code),
                onChanged: (value) =>
                    _applyQuery(effective.copyWith(entityType: value)),
              ),
              _FilterSelect(
                label: strings(PlatformAdminKeys.filterAuditActor),
                fieldKey: const Key('audit-filter-role'),
                value: effective.actor,
                options: options?.actorRoles ?? const <String>[],
                allLabel: strings(PlatformAdminKeys.auditAllRoles),
                labelOf: (code) => auditRoleLabel(strings, code),
                onChanged: (value) =>
                    _applyQuery(effective.copyWith(actor: value)),
              ),
              _AuditDateField(
                label: strings(PlatformAdminKeys.filterAuditDateFrom),
                valueIso: effective.dateFrom,
                localeName: localeName,
                strings: strings,
                fieldKey: const Key('audit-filter-from'),
                clearKey: const Key('audit-date-from-clear'),
                onPick: (picked) =>
                    _applyQuery(effective.copyWith(dateFrom: _isoDate(picked))),
                onClear: () => _applyQuery(effective.copyWith(dateFrom: '')),
              ),
              _AuditDateField(
                label: strings(PlatformAdminKeys.filterAuditDateTo),
                valueIso: effective.dateTo,
                localeName: localeName,
                strings: strings,
                fieldKey: const Key('audit-filter-to'),
                clearKey: const Key('audit-date-to-clear'),
                onPick: (picked) =>
                    _applyQuery(effective.copyWith(dateTo: _isoDate(picked))),
                onClear: () => _applyQuery(effective.copyWith(dateTo: '')),
              ),
              if (_hasAnyFilter)
                PtButton(
                  key: const Key('audit-clear-filters'),
                  label: strings(PlatformAdminKeys.buttonClearFilters),
                  variant: PtButtonVariant.ghost,
                  onPressed: _clearAll,
                ),
            ],
          ),
          if (_dateError) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                strings(PlatformAdminKeys.auditDateRangeError),
                key: const Key('audit-date-range-error'),
                style: type.meta.copyWith(
                  color: PtPalette.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      );
    } else {
      final badge = _activeFilterCount(effective);
      filters = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _searchField(strings),
          const SizedBox(height: 12),
          Row(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('audit-filters-button'),
                  borderRadius: BorderRadius.circular(PtShape.pill),
                  onTap: () => _showFiltersSheet(strings, options),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: PtPalette.card,
                      borderRadius: BorderRadius.circular(PtShape.pill),
                      border: Border.all(color: PtPalette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: PtPalette.ink,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          strings(PlatformAdminKeys.translationReviewFilters),
                          style: type.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (badge > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            constraints: const BoxConstraints(
                              minWidth: 22,
                              minHeight: 22,
                            ),
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: PtPalette.accent,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '$badge',
                              style: type.micro.copyWith(
                                color: PtPalette.onAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    Widget body() {
      return pageAsync.when(
        loading: () => const _AuditSkeleton(),
        error: (error, _) => PtError(
          key: const Key('audit-error'),
          message: strings(CommonKeys.stateError),
          retryLabel: strings(CommonKeys.buttonRetry),
          onRetry: () => ref.invalidate(auditEventsPageProvider(effective)),
        ),
        data: (page) {
          if (page.items.isEmpty) {
            return PtEmpty(
              key: const Key('audit-empty'),
              icon: Icons.history_toggle_off_rounded,
              title: strings(PlatformAdminKeys.auditEmptyTitle),
              message: strings(PlatformAdminKeys.auditEmptyBody),
              action: PtButton(
                key: const Key('audit-empty-clear'),
                label: strings(PlatformAdminKeys.buttonClearFilters),
                variant: PtButtonVariant.tonal,
                onPressed: _clearAll,
              ),
            );
          }
          final pages = page.size <= 0
              ? 1
              : ((page.total + page.size - 1) ~/ page.size).clamp(1, 1 << 30);
          final pager = _AuditPager(
            strings: strings,
            page: page.page,
            pages: pages,
            total: page.total,
            onPrevious: page.page <= 0
                ? null
                : () => _applyQuery(
                    effective.copyWith(page: page.page - 1),
                    resetPage: false,
                  ),
            onNext: page.page + 1 >= pages
                ? null
                : () => _applyQuery(
                    effective.copyWith(page: page.page + 1),
                    resetPage: false,
                  ),
          );
          return _AuditSurface(
            strings: strings,
            events: page.items,
            isDesktop: isDesktop,
            showReasonColumn: width >= 1200,
            localeName: localeName,
            onOpen: (event) => _openDetail(event, strings),
            footer: pager,
          );
        },
      );
    }

    final floatingAction = isDesktop
        ? null
        : PtFloatingAction(
            key: const Key('audit-export'),
            label: strings(PlatformAdminKeys.auditExportButton),
            icon: Icons.download_rounded,
            loading: _exporting,
            onPressed: _exporting ? null : () => _showExportSheet(strings),
          );

    // One scrolling column at every width: the table surface sizes to its
    // rows (pager in its footer), so a short page never shows an empty card.
    final layout = SingleChildScrollView(
      padding: context.ptGutterInsets.add(
        EdgeInsets.only(top: 24, bottom: isDesktop ? 24 : 128),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 16),
          filters,
          const SizedBox(height: 16),
          body(),
        ],
      ),
    );

    return PtShell(
      currentRoute: '/audit-log',
      floatingAction: floatingAction,
      child: layout,
    );
  }
}

class _FilterSelect extends StatelessWidget {
  const _FilterSelect({
    required this.label,
    required this.value,
    required this.options,
    required this.allLabel,
    required this.onChanged,
    this.fieldKey,
    this.labelOf,
  });

  final String label;
  final String value;
  final List<String> options;
  final String allLabel;
  final ValueChanged<String> onChanged;
  final Key? fieldKey;

  /// Display label for a served code; the code itself stays the value.
  final String Function(String code)? labelOf;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return SizedBox(
      key: ValueKey('audit-select-$value-${options.length}'),
      width: 200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: type.meta.copyWith(
              color: PtPalette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 48,
            child: DropdownButtonFormField<String>(
              key: fieldKey,
              initialValue: value.isEmpty || options.contains(value)
                  ? value
                  : null,
              isExpanded: true,
              style: type.body,
              icon: const Icon(
                Icons.expand_more_rounded,
                size: 20,
                color: PtPalette.muted,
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
                  borderSide: const BorderSide(color: PtPalette.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(PtShape.field),
                  borderSide: const BorderSide(
                    color: PtPalette.focus,
                    width: 2,
                  ),
                ),
              ),
              items: <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(value: '', child: Text(allLabel)),
                for (final option in options)
                  DropdownMenuItem<String>(
                    value: option,
                    child: Text(labelOf?.call(option) ?? option),
                  ),
              ],
              onChanged: (next) => onChanged(next ?? ''),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditDateField extends StatelessWidget {
  const _AuditDateField({
    required this.label,
    required this.valueIso,
    required this.localeName,
    required this.strings,
    required this.fieldKey,
    required this.clearKey,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final String valueIso;
  final String localeName;
  final UiStrings strings;
  final Key fieldKey;
  final Key clearKey;
  final ValueChanged<DateTime> onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final hasValue = valueIso.isNotEmpty;
    return SizedBox(
      width: 200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: type.meta.copyWith(
              color: PtPalette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Material(
            key: fieldKey,
            color: PtPalette.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(PtShape.field),
              side: const BorderSide(color: PtPalette.border),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(PtShape.field),
              onTap: () async {
                final initial = DateTime.tryParse(valueIso) ?? DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  locale: Localizations.localeOf(context),
                );
                if (picked != null) onPick(picked);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 6, 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      size: 18,
                      color: PtPalette.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        hasValue
                            ? _displayDate(valueIso, localeName)
                            : strings(PlatformAdminKeys.auditAnyDate),
                        style: hasValue
                            ? type.body
                            : type.body.copyWith(color: PtPalette.muted),
                      ),
                    ),
                    if (hasValue)
                      PtIconButton(
                        key: clearKey,
                        icon: Icons.close_rounded,
                        semanticLabel: strings(
                          PlatformAdminKeys.auditDateClear,
                        ),
                        onPressed: onClear,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportOptionRow extends StatelessWidget {
  const _ExportOptionRow({
    required this.rowKey,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final Key rowKey;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: rowKey,
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: PtPalette.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: context.ptType.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: PtPalette.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuditPager extends StatelessWidget {
  const _AuditPager({
    required this.strings,
    required this.page,
    required this.pages,
    required this.total,
    required this.onPrevious,
    required this.onNext,
  });

  final UiStrings strings;
  final int page;
  final int pages;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 12),
      child: Row(
        children: [
          PtIconButton(
            key: const Key('audit-page-prev'),
            icon: isRtl
                ? Icons.chevron_right_rounded
                : Icons.chevron_left_rounded,
            semanticLabel: strings(CommonKeys.buttonPrevious),
            onPressed: onPrevious,
          ),
          Expanded(
            child: Text(
              strings(PlatformAdminKeys.paginationPageInfo, <String, Object?>{
                'page': page + 1,
                'pages': pages,
                'total': total,
              }),
              textAlign: TextAlign.center,
              style: context.ptType.meta.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          PtIconButton(
            key: const Key('audit-page-next'),
            icon: isRtl
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            semanticLabel: strings(CommonKeys.buttonNext),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _AuditSurface extends StatelessWidget {
  const _AuditSurface({
    required this.strings,
    required this.events,
    required this.isDesktop,
    required this.showReasonColumn,
    required this.localeName,
    required this.onOpen,
    required this.footer,
  });

  final UiStrings strings;
  final List<PlatformAuditEvent> events;
  final bool isDesktop;

  /// Reason gets its own column only at >= 1200 px; below that the row
  /// renders the reason as a pill under the action instead.
  final bool showReasonColumn;
  final String localeName;
  final ValueChanged<PlatformAuditEvent> onOpen;

  /// Pager, rendered as the card footer inside the surface.
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    Widget cell(String text, {required int flex, double? fontSize}) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: type.meta.copyWith(
          color: PtPalette.ink,
          fontWeight: FontWeight.w600,
          fontSize: fontSize,
        ),
      ),
    );
    Widget headerRow() => Container(
      color: PtPalette.sunken,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
      child: Row(
        children: [
          cell(
            strings(PlatformAdminKeys.tableAuditOccurredAt),
            flex: 3,
            fontSize: 14,
          ),
          cell(strings(PlatformAdminKeys.filterAuditAction), flex: 3),
          cell(strings(PlatformAdminKeys.tableAuditEntity), flex: 3),
          cell(strings(PlatformAdminKeys.tableAuditActor), flex: 2),
          if (showReasonColumn) cell(strings(CommonKeys.fieldReason), flex: 3),
          const SizedBox(width: 28),
        ],
      ),
    );

    final rows = <Widget>[
      for (var i = 0; i < events.length; i++) ...[
        if (i > 0)
          const Divider(height: 1, thickness: 1, color: PtPalette.border),
        _AuditRow(
          strings: strings,
          event: events[i],
          isDesktop: isDesktop,
          showReasonColumn: showReasonColumn,
          localeName: localeName,
          onTap: () => onOpen(events[i]),
        ),
      ],
    ];

    // The surface sizes to its rows (shrink-wrap list); the pager is the
    // card footer, so there is no empty card below a short page.
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDesktop) ...[
          headerRow(),
          const Divider(height: 1, thickness: 1, color: PtPalette.border),
        ],
        ListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: rows,
        ),
        const Divider(height: 1, thickness: 1, color: PtPalette.border),
        footer,
      ],
    );

    return PtSurface(
      key: const Key('audit-table'),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PtShape.card),
        child: content,
      ),
    );
  }
}

class _AuditRow extends StatelessWidget {
  const _AuditRow({
    required this.strings,
    required this.event,
    required this.isDesktop,
    required this.showReasonColumn,
    required this.localeName,
    required this.onTap,
  });

  final UiStrings strings;
  final PlatformAuditEvent event;
  final bool isDesktop;
  final bool showReasonColumn;
  final String localeName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final time = _auditTimeLabel(event.occurredAt, localeName);
    final action = auditActionLabel(strings, event.action);
    final entityLabel = auditEntityLabel(strings, event.entityType);
    final roleLabel = auditRoleLabel(strings, event.actorRole);
    final hasReason = event.reasonCode.trim().isNotEmpty;
    final reasonLabel = hasReason
        ? auditReasonLabel(strings, event.reasonCode)
        : '';
    final entityLine = '$entityLabel · ${_shortId(event.entityId)}';

    final row = Material(
      key: Key('audit-row-${event.id}'),
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
          child: isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        time,
                        style: type.body.copyWith(fontSize: 14),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: showReasonColumn
                          ? Text(
                              action,
                              style: type.body.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  action,
                                  style: type.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (hasReason) ...[
                                  const SizedBox(height: 4),
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: PtPill(
                                      label: reasonLabel,
                                      tone: PtTone.warning,
                                      showDot: false,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          entityLine,
                          style: type.meta.copyWith(
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(flex: 2, child: Text(roleLabel, style: type.body)),
                    if (showReasonColumn)
                      Expanded(
                        flex: 3,
                        child: hasReason
                            ? Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: PtPill(
                                  label: reasonLabel,
                                  tone: PtTone.warning,
                                  showDot: false,
                                ),
                              )
                            : Text(_emptyMark, style: type.meta),
                      ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: PtPalette.muted,
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            time,
                            style: type.meta.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: PtPalette.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      action,
                      style: type.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(entityLine, style: type.meta),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PtPill(
                          label: roleLabel,
                          tone: PtTone.neutral,
                          showDot: false,
                        ),
                        if (hasReason)
                          PtPill(
                            label: reasonLabel,
                            tone: PtTone.warning,
                            showDot: false,
                          ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
    return row;
  }
}

class _AuditSkeleton extends StatelessWidget {
  const _AuditSkeleton();

  @override
  Widget build(BuildContext context) {
    return PtSurface(
      key: const Key('audit-loading'),
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 6; i++) ...[
            if (i > 0) const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(child: PtSkeleton(height: 16)),
                SizedBox(width: 16),
                Expanded(child: PtSkeleton(height: 16)),
                SizedBox(width: 16),
                Expanded(child: PtSkeleton(height: 16)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AuditFiltersSheetContent extends ConsumerStatefulWidget {
  const _AuditFiltersSheetContent({
    required this.strings,
    required this.options,
    required this.initial,
  });

  final UiStrings strings;
  final AuditFilterOptions? options;
  final AuditQuery initial;

  @override
  ConsumerState<_AuditFiltersSheetContent> createState() =>
      _AuditFiltersSheetContentState();
}

class _AuditFiltersSheetContentState
    extends ConsumerState<_AuditFiltersSheetContent> {
  late String _action;
  late String _entity;
  late String _role;
  late String _from;
  late String _to;
  late String _sort;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _action = widget.initial.action;
    _entity = widget.initial.entityType;
    _role = widget.initial.actor;
    _from = widget.initial.dateFrom;
    _to = widget.initial.dateTo;
    _sort = widget.initial.sort;
  }

  void _reset() {
    setState(() {
      _action = '';
      _entity = '';
      _role = '';
      _from = '';
      _to = '';
      _sort = 'occurredAt,desc';
      _error = false;
    });
  }

  void _apply() {
    if (_rangeInvalid(_from, _to)) {
      setState(() => _error = true);
      return;
    }
    Navigator.of(context).pop(
      AuditQuery(
        action: _action,
        entityType: _entity,
        actor: _role,
        dateFrom: _from,
        dateTo: _to,
        search: widget.initial.search,
        sort: _sort,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final options = widget.options;
    final localeName = Localizations.localeOf(context).toString();
    return PtSheet(
      title: strings(PlatformAdminKeys.translationReviewFilters),
      trailing: PtIconButton(
        icon: Icons.close_rounded,
        semanticLabel: strings(CommonKeys.buttonClose),
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: Flexible(
        child: ListView(
          shrinkWrap: true,
          children: [
            _FilterSelect(
              label: strings(PlatformAdminKeys.filterAuditAction),
              fieldKey: const Key('audit-filter-action'),
              value: _action,
              options: options?.actions ?? const <String>[],
              allLabel: strings(PlatformAdminKeys.auditAllActions),
              labelOf: (code) => auditActionLabel(strings, code),
              onChanged: (value) => setState(() => _action = value),
            ),
            const SizedBox(height: 12),
            _FilterSelect(
              label: strings(PlatformAdminKeys.filterAuditEntityType),
              fieldKey: const Key('audit-filter-entity'),
              value: _entity,
              options: options?.entityTypes ?? const <String>[],
              allLabel: strings(PlatformAdminKeys.auditAllTypes),
              labelOf: (code) => auditEntityLabel(strings, code),
              onChanged: (value) => setState(() => _entity = value),
            ),
            const SizedBox(height: 12),
            _FilterSelect(
              label: strings(PlatformAdminKeys.filterAuditActor),
              fieldKey: const Key('audit-filter-role'),
              value: _role,
              options: options?.actorRoles ?? const <String>[],
              allLabel: strings(PlatformAdminKeys.auditAllRoles),
              labelOf: (code) => auditRoleLabel(strings, code),
              onChanged: (value) => setState(() => _role = value),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _AuditDateField(
                  label: strings(PlatformAdminKeys.filterAuditDateFrom),
                  valueIso: _from,
                  localeName: localeName,
                  strings: strings,
                  fieldKey: const Key('audit-filter-from'),
                  clearKey: const Key('audit-date-from-clear'),
                  onPick: (picked) => setState(() => _from = _isoDate(picked)),
                  onClear: () => setState(() => _from = ''),
                ),
                _AuditDateField(
                  label: strings(PlatformAdminKeys.filterAuditDateTo),
                  valueIso: _to,
                  localeName: localeName,
                  strings: strings,
                  fieldKey: const Key('audit-filter-to'),
                  clearKey: const Key('audit-date-to-clear'),
                  onPick: (picked) => setState(() => _to = _isoDate(picked)),
                  onClear: () => setState(() => _to = ''),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  strings(PlatformAdminKeys.auditSort),
                  style: context.ptType.meta.copyWith(
                    color: PtPalette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  key: ValueKey('audit-sort-sheet-$_sort'),
                  height: 48,
                  child: DropdownButtonFormField<String>(
                    key: const Key('audit-filter-sort-sheet'),
                    initialValue: _sort,
                    isExpanded: true,
                    style: context.ptType.body,
                    icon: const Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: PtPalette.muted,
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
                        borderSide: const BorderSide(color: PtPalette.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(PtShape.field),
                        borderSide: const BorderSide(
                          color: PtPalette.focus,
                          width: 2,
                        ),
                      ),
                    ),
                    items: <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(
                        value: 'occurredAt,desc',
                        child: Text(
                          strings(PlatformAdminKeys.filterAuditNewestFirst),
                        ),
                      ),
                      DropdownMenuItem<String>(
                        value: 'occurredAt,asc',
                        child: Text(
                          strings(PlatformAdminKeys.filterAuditOldestFirst),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _sort = value);
                    },
                  ),
                ),
              ],
            ),
            if (_error) ...[
              const SizedBox(height: 12),
              Text(
                strings(PlatformAdminKeys.auditDateRangeError),
                key: const Key('audit-date-range-error'),
                style: context.ptType.meta.copyWith(
                  color: PtPalette.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                PtButton(
                  key: const Key('audit-filters-reset'),
                  label: strings(PlatformAdminKeys.translationReviewReset),
                  variant: PtButtonVariant.ghost,
                  onPressed: _reset,
                ),
                PtButton(
                  key: const Key('audit-filters-apply'),
                  label: strings(PlatformAdminKeys.translationReviewApply),
                  onPressed: _apply,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditDetailSheet extends StatelessWidget {
  const _AuditDetailSheet({
    required this.strings,
    required this.event,
    required this.localeName,
  });

  final UiStrings strings;
  final PlatformAuditEvent event;
  final String localeName;

  Widget _row(BuildContext context, String label, Widget value) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 140, child: Text(label, style: context.ptType.meta)),
          const SizedBox(width: 12),
          Expanded(child: value),
        ],
      ),
    );
  }

  Widget _mono(
    BuildContext context,
    String text, {
    bool muted = false,
    bool tabular = true,
  }) {
    return SelectableText(
      text,
      style: context.ptType.body.copyWith(
        fontFeatures: tabular
            ? const <FontFeature>[FontFeature.tabularFigures()]
            : null,
        color: muted ? PtPalette.muted : PtPalette.ink,
      ),
    );
  }

  Widget _metadata(BuildContext context) {
    final type = context.ptType;
    final raw = event.metadataJson.trim();
    if (raw.isEmpty) {
      return Text(_emptyMark, style: type.body);
    }
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      decoded = null;
    }
    final boxDecoration = BoxDecoration(
      color: PtPalette.sunken,
      borderRadius: BorderRadius.circular(PtShape.control),
      border: Border.all(color: PtPalette.border),
    );
    if (decoded is Map) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.all(12),
        decoration: boxDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in decoded.entries) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      entry.key.toString(),
                      style: type.meta.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _mono(context, '${entry.value}')),
                ],
              ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      );
    }
    final pretty = decoded == null
        ? raw
        : const JsonEncoder.withIndent('  ').convert(decoded);
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.all(12),
      decoration: boxDecoration,
      child: _mono(context, pretty, muted: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final hasReason = event.reasonCode.trim().isNotEmpty;
    final reasonLabel = hasReason
        ? auditReasonLabel(strings, event.reasonCode)
        : '';
    final actorId = event.actorUserId;
    return PtSheet(
      key: const Key('audit-detail-sheet'),
      title: auditActionLabel(strings, event.action),
      trailing: PtIconButton(
        icon: Icons.close_rounded,
        semanticLabel: strings(CommonKeys.buttonClose),
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                _row(
                  context,
                  strings(PlatformAdminKeys.auditDetailId),
                  _mono(context, event.id),
                ),
                const Divider(height: 1, color: PtPalette.border),
                _row(
                  context,
                  strings(PlatformAdminKeys.filterAuditAction),
                  Text(
                    auditActionLabel(strings, event.action),
                    style: type.body,
                  ),
                ),
                const Divider(height: 1, color: PtPalette.border),
                _row(
                  context,
                  strings(PlatformAdminKeys.tableAuditEntity),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: _mono(
                      context,
                      '${auditEntityLabel(strings, event.entityType)} · ${event.entityId}',
                    ),
                  ),
                ),
                const Divider(height: 1, color: PtPalette.border),
                _row(
                  context,
                  strings(PlatformAdminKeys.tableAuditActor),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        auditRoleLabel(strings, event.actorRole),
                        style: type.body,
                      ),
                      if (actorId != null && actorId.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        _mono(context, _shortId(actorId), muted: true),
                      ],
                    ],
                  ),
                ),
                if (event.workshopId != null &&
                    event.workshopId!.isNotEmpty &&
                    event.workshopId != event.entityId) ...[
                  const Divider(height: 1, color: PtPalette.border),
                  _row(
                    context,
                    auditEntityLabel(strings, 'WORKSHOP'),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: _mono(context, event.workshopId!),
                    ),
                  ),
                ],
                const Divider(height: 1, color: PtPalette.border),
                _row(
                  context,
                  strings(PlatformAdminKeys.tableAuditOccurredAt),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _auditTimeLabel(event.occurredAt, localeName),
                        style: type.body,
                      ),
                      const SizedBox(height: 2),
                      _mono(
                        context,
                        event.occurredAt,
                        muted: true,
                        tabular: false,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: PtPalette.border),
                _row(
                  context,
                  strings(CommonKeys.fieldReason),
                  hasReason
                      ? Text(reasonLabel, style: type.body)
                      : Text(_emptyMark, style: type.body),
                ),
                const Divider(height: 1, color: PtPalette.border),
                _row(
                  context,
                  strings(PlatformAdminKeys.auditMetadata),
                  _metadata(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: PtButton(
              key: const Key('audit-detail-close'),
              label: strings(CommonKeys.buttonClose),
              variant: PtButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}
