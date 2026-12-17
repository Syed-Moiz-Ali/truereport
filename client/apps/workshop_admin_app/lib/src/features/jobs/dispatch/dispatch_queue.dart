import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/features/jobs/queue/jobs_queue_actions.dart';
import 'package:workshop_admin_app/src/features/jobs/record/job_record_page.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_source.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Workshop Admin Jobs Queue ("The Bench") — URL-driven filters, search,
/// pagination, and a single grouped list pattern composed from `Ws*` primitives.
class DispatchQueuePage extends ConsumerStatefulWidget {
  const DispatchQueuePage({
    this.initialStatus = '',
    this.initialQuery = '',
    this.initialPage = 0,
    super.key,
  });

  final String initialStatus;
  final String initialQuery;
  final int initialPage;

  @override
  ConsumerState<DispatchQueuePage> createState() => _DispatchQueuePageState();
}

class _DispatchQueuePageState extends ConsumerState<DispatchQueuePage> {
  static const _size = 20;
  late final TextEditingController _search;
  Timer? _debounce;
  late String _status;
  late String _query;
  late int _page;
  String? _banner;

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus.trim();
    _query = widget.initialQuery.trim();
    _page = widget.initialPage < 0 ? 0 : widget.initialPage;
    _search = TextEditingController(text: _query);
  }

  @override
  void didUpdateWidget(covariant DispatchQueuePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextStatus = widget.initialStatus.trim();
    final nextQuery = widget.initialQuery.trim();
    final nextPage = widget.initialPage < 0 ? 0 : widget.initialPage;
    if (nextStatus != _status || nextQuery != _query || nextPage != _page) {
      _debounce?.cancel();
      _status = nextStatus;
      _query = nextQuery;
      _page = nextPage;
      if (_search.text != _query) {
        _search.text = _query;
        _search.selection = TextSelection.collapsed(offset: _query.length);
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  String get _key =>
      cleanJobsKey(page: _page, size: _size, status: _status, search: _query);

  void _syncUrl() {
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final qp = <String, String>{
      if (_status.isNotEmpty) 'status': _status,
      if (_query.isNotEmpty) 'q': _query,
      if (_page > 0) 'page': '$_page',
    };
    final location = Uri(
      path: '/workshop/jobs',
      queryParameters: qp.isEmpty ? null : qp,
    ).toString();
    context.replace(location);
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final trimmed = value.trim();
      if (trimmed == _query && _page == 0) return;
      setState(() {
        _query = trimmed;
        _page = 0;
      });
      _syncUrl();
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    if (_query.isEmpty && _page == 0) {
      setState(() {});
      return;
    }
    setState(() {
      _query = '';
      _page = 0;
    });
    _syncUrl();
  }

  void _selectStatus(String status) {
    if (_status == status && _page == 0) return;
    setState(() {
      _status = status;
      _page = 0;
    });
    _syncUrl();
  }

  void _clearAllFilters() {
    _debounce?.cancel();
    _search.clear();
    setState(() {
      _status = '';
      _query = '';
      _page = 0;
    });
    _syncUrl();
  }

  void _goToPage(int nextPage) {
    if (nextPage < 0 || nextPage == _page) return;
    setState(() => _page = nextPage);
    _syncUrl();
  }

  void _openDetail(CleanJob job) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      context.go('/workshop/jobs/${job.id}');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: WsPalette.page,
          body: JobRecordPage(jobId: job.id),
        ),
      ),
    );
  }

  void _refresh() {
    ref.invalidate(cleanJobsProvider(_key));
    ref.invalidate(cleanJobCountsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final jobsAsync = ref.watch(cleanJobsProvider(_key));
    final counts = ref.watch(cleanJobCountsProvider).value;
    final statuses =
        ref.watch(statusesProvider('job')).value ?? const <ReferenceRecord>[];
    final actions = JobsQueueActions(
      context: context,
      ref: ref,
      onRefresh: _refresh,
      onConflict: (message) => setState(() => _banner = message),
    );

    final filtered = _status.isNotEmpty || _query.isNotEmpty;

    return RefreshIndicator(
      color: WsPalette.accent,
      backgroundColor: WsPalette.card,
      onRefresh: () async {
        _refresh();
        try {
          await ref.read(cleanJobsProvider(_key).future);
        } catch (_) {
          // Error state renders inline.
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: context.gutter.add(
              const EdgeInsetsDirectional.symmetric(vertical: 24),
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _QueueHeader(counts: counts, onCreate: actions.openCreate),
                  const SizedBox(height: 16),
                  _QueueControls(
                    searchController: _search,
                    onSearchChanged: _onSearchChanged,
                    onClearSearch: _clearSearch,
                    onRefresh: _refresh,
                    counts: counts,
                    statuses: statuses,
                    selectedStatus: _status,
                    onSelectStatus: _selectStatus,
                  ),
                  if (_banner != null) ...[
                    const SizedBox(height: 16),
                    WsBanner(
                      message: _banner!,
                      tone: WsTone.danger,
                      onDismiss: () => setState(() => _banner = null),
                    ),
                  ],
                  const SizedBox(height: 16),
                  jobsAsync.when(
                    loading: () => const _QueueSkeleton(),
                    error: (_, _) => WsError(
                      message: t(WorkshopAdminKeys.commonLoadFailed),
                      retryLabel: t(WorkshopAdminKeys.retryAction),
                      onRetry: _refresh,
                    ),
                    data: (page) {
                      if (page.items.isEmpty) {
                        return WsEmpty(
                          icon: Icons.work_outline,
                          title: filtered
                              ? t(WorkshopAdminKeys.jobsNoJobsInView)
                              : t(WorkshopAdminKeys.jobsEmptyFirstUseTitle),
                          body: filtered
                              ? t(WorkshopAdminKeys.noResults)
                              : t(WorkshopAdminKeys.jobsEmptyFirstUseBody),
                          action: WsButton(
                            key: Key(
                              filtered
                                  ? 'jobs-clear-filters'
                                  : 'jobs-empty-create',
                            ),
                            label: filtered
                                ? t(WorkshopAdminKeys.jobsClearFilters)
                                : t(WorkshopAdminKeys.jobsCreateCta),
                            icon: filtered ? null : Icons.add,
                            onPressed: filtered
                                ? _clearAllFilters
                                : actions.openCreate,
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          WsSurface(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 0; i < page.items.length; i++)
                                  _JobQueueRow(
                                    job: page.items[i],
                                    statuses: statuses,
                                    showDivider: i < page.items.length - 1,
                                    onTap: () => _openDetail(page.items[i]),
                                  ),
                              ],
                            ),
                          ),
                          if (page.totalPages > 1) ...[
                            const SizedBox(height: 16),
                            _QueuePager(
                              page: page,
                              onPrev: _page > 0
                                  ? () => _goToPage(_page - 1)
                                  : null,
                              onNext: _page + 1 < page.totalPages
                                  ? () => _goToPage(_page + 1)
                                  : null,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueHeader extends StatelessWidget {
  const _QueueHeader({required this.counts, required this.onCreate});

  final CleanJobCounts? counts;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final width = MediaQuery.sizeOf(context).width;
    final locale = Localizations.localeOf(context).toString();
    final subtitle = counts == null
        ? t(WorkshopAdminKeys.jobsQueueSubtitle)
        : t(WorkshopAdminKeys.jobsCountSummary)
              .replaceAll(
                '{total}',
                wsCompactNumber(counts!.total, locale: locale),
              )
              .replaceAll(
                '{review}',
                wsCompactNumber(counts!.pendingReview, locale: locale),
              );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(WorkshopAdminKeys.jobsTab),
                style: type.pageFor(width).copyWith(color: WsPalette.ink),
              ),
              const SizedBox(height: 4),
              WsLiveCounter(
                key: const Key('jobs-count-summary'),
                label: subtitle,
                value: '',
                child: Text(
                  subtitle,
                  style: type.meta.copyWith(color: WsPalette.muted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        WsButton(
          key: const Key('jobs-new-job'),
          label: t(WorkshopAdminKeys.newJob),
          icon: Icons.add,
          onPressed: onCreate,
          variant: WsButtonVariant.primary,
        ),
      ],
    );
  }
}

class _QueueControls extends StatelessWidget {
  const _QueueControls({
    required this.searchController,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onRefresh,
    required this.counts,
    required this.statuses,
    required this.selectedStatus,
    required this.onSelectStatus,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onRefresh;
  final CleanJobCounts? counts;
  final List<ReferenceRecord> statuses;
  final String selectedStatus;
  final ValueChanged<String> onSelectStatus;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final phone = context.isPhone;
    final locale = Localizations.localeOf(context).toString();

    final searchField = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: phone ? double.infinity : 320),
      child: _QueueSearchField(
        controller: searchController,
        hintText: t(WorkshopAdminKeys.search),
        onChanged: onSearchChanged,
        onClear: onClearSearch,
      ),
    );

    final chips = <Widget>[
      _FilterChip(
        key: const Key('jobs-filter-all'),
        label: counts == null
            ? t(WorkshopAdminKeys.filterAll)
            : '${t(WorkshopAdminKeys.filterAll)} ${wsCompactNumber(counts!.total, locale: locale)}',
        selected: selectedStatus.isEmpty,
        onTap: () => onSelectStatus(''),
      ),
      for (final record in statuses)
        if (_showFilter(counts, record.code, selectedStatus))
          _FilterChip(
            key: Key('jobs-filter-${record.code}'),
            label:
                '${_statusLabel(t, record)} ${wsCompactNumber(_countFor(counts, record.code) ?? 0, locale: locale)}',
            selected: selectedStatus == record.code,
            onTap: () => onSelectStatus(record.code),
          ),
    ];

    final filterList = phone
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < chips.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  chips[i],
                ],
              ],
            ),
          )
        : Wrap(spacing: 8, runSpacing: 8, children: chips);

    final refreshButton = WsIconButton(
      key: const Key('jobs-refresh'),
      icon: Icons.refresh,
      semanticLabel: t(WorkshopAdminKeys.retry),
      onPressed: onRefresh,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (phone) Expanded(child: searchField) else searchField,
            if (!phone) const Spacer(),
            const SizedBox(width: 12),
            refreshButton,
          ],
        ),
        const SizedBox(height: 12),
        filterList,
      ],
    );
  }

  static bool _showFilter(
    CleanJobCounts? counts,
    String code,
    String selectedStatus,
  ) {
    if (selectedStatus == code) return true;
    final count = _countFor(counts, code);
    return count != null && count > 0;
  }

  static String _statusLabel(UiStrings t, ReferenceRecord record) {
    return referenceLabelFor(record, strings: t) ??
        humanizeReferenceCode(record.code);
  }

  static int? _countFor(CleanJobCounts? counts, String status) {
    if (counts == null) return null;
    return switch (status) {
      'DRAFT' => counts.draft,
      'SCHEDULED' => counts.scheduled,
      'ASSIGNED' => counts.assigned,
      'IN_PROGRESS' => counts.inProgress,
      'PENDING_REVIEW' => counts.pendingReview,
      'APPROVED' => counts.approved,
      'PUBLISHED' => counts.published,
      'REJECTED' => counts.rejected,
      'CANCELLED' => counts.cancelled,
      'CLOSED' => counts.closed,
      _ => null,
    };
  }
}

class _QueueSearchField extends StatelessWidget {
  const _QueueSearchField({
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return SizedBox(
      height: 48,
      child: TextField(
        key: const Key('jobs-search'),
        controller: controller,
        onChanged: onChanged,
        style: type.body.copyWith(color: WsPalette.ink),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: type.body.copyWith(color: WsPalette.muted),
          filled: true,
          fillColor: WsPalette.card,
          prefixIcon: const Icon(
            Icons.search,
            size: 20,
            color: WsPalette.muted,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  key: const Key('jobs-search-clear'),
                  onPressed: onClear,
                  tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                  icon: const Icon(
                    Icons.close,
                    size: 18,
                    color: WsPalette.muted,
                  ),
                ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(WsShape.field),
            borderSide: const BorderSide(color: WsPalette.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(WsShape.field),
            borderSide: const BorderSide(color: WsPalette.focus, width: 2),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
    final bg = selected ? WsPalette.accent : WsPalette.canvas;
    final fg = selected ? WsPalette.onAccent : WsPalette.ink;
    return WsLiveCounter(
      button: true,
      selected: selected,
      label: label,
      value: '',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(WsShape.pill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(WsShape.pill),
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 14,
              vertical: 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.wsType.meta.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JobQueueRow extends StatelessWidget {
  const _JobQueueRow({
    required this.job,
    required this.statuses,
    required this.showDivider,
    required this.onTap,
  });

  final CleanJob job;
  final List<ReferenceRecord> statuses;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final phone = context.isPhone;
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final statusInfo = _resolveJobStatus(t, statuses, job.status);
    final tileColors = wsToneColors(statusInfo.tone);

    final vehicle = wsJobTitle(
      make: job.vehicleMake,
      model: job.vehicleModel,
      customer: job.customerName,
    );
    final updatedAgo = wsRelativeTime(
      DateTime.tryParse(job.updatedAt ?? job.createdAt ?? ''),
      minutes: t(WorkshopAdminKeys.dashAgoMinutes),
      hours: t(WorkshopAdminKeys.dashAgoHours),
      days: t(WorkshopAdminKeys.dashAgoDays),
    );
    final technician = (job.assignedTechnicianName ?? '').trim().isNotEmpty
        ? job.assignedTechnicianName!.trim()
        : t(WorkshopAdminKeys.unassigned);
    final meta = wsMetaLine([job.customerName, technician, updatedAgo]);

    final statusPill = WsPill(label: statusInfo.label, tone: statusInfo.tone);

    return WsRowTile(
      key: Key('job-${job.id}'),
      showDivider: showDivider,
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tileColors.bg,
          borderRadius: BorderRadius.circular(WsShape.control),
        ),
        child: Icon(
          Icons.directions_car_outlined,
          size: 20,
          color: tileColors.fg,
        ),
      ),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WsLtrText(
            job.reference,
            maxLines: 1,
            overflow: TextOverflow.visible,
            style: type.cardTitle.copyWith(color: WsPalette.ink),
          ),
          Text(' · ', style: type.cardTitle.copyWith(color: WsPalette.muted)),
          Expanded(
            child: Text(
              vehicle,
              maxLines: phone ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: type.cardTitle.copyWith(color: WsPalette.ink),
            ),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          if (phone) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (hasJobSource(job.source)) JobSourcePill(source: job.source),
                statusPill,
              ],
            ),
          ],
        ],
      ),
      trailing: phone
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasJobSource(job.source)) ...[
                  JobSourcePill(source: job.source),
                  const SizedBox(width: 8),
                ],
                statusPill,
                const SizedBox(width: 8),
                Icon(
                  isRtl ? Icons.chevron_left : Icons.chevron_right,
                  size: 18,
                  color: WsPalette.muted,
                ),
              ],
            ),
    );
  }
}

class _QueuePager extends StatelessWidget {
  const _QueuePager({
    required this.page,
    required this.onPrev,
    required this.onNext,
  });

  final JobPage page;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final start = page.page * page.size + 1;
    final end = start + page.items.length - 1;
    final range = t(WorkshopAdminKeys.jobsPageRange)
        .replaceAll('{start}', wsCompactNumber(start, locale: locale))
        .replaceAll('{end}', wsCompactNumber(end, locale: locale))
        .replaceAll('{total}', wsCompactNumber(page.total, locale: locale));

    return Row(
      children: [
        Text(
          range,
          key: const Key('jobs-pager-range'),
          style: context.wsType.meta.copyWith(color: WsPalette.muted),
        ),
        const Spacer(),
        WsIconButton(
          key: const Key('jobs-prev-page'),
          icon: Icons.chevron_left,
          semanticLabel: t(WorkshopAdminKeys.commonPrevious),
          onPressed: onPrev,
        ),
        const SizedBox(width: 8),
        WsIconButton(
          key: const Key('jobs-next-page'),
          icon: Icons.chevron_right,
          semanticLabel: t(WorkshopAdminKeys.commonNext),
          onPressed: onNext,
        ),
      ],
    );
  }
}

class _QueueSkeleton extends StatelessWidget {
  const _QueueSkeleton();

  @override
  Widget build(BuildContext context) {
    final phone = context.isPhone;
    final rowHeight = phone ? WsRow.phone : WsRow.desktop;
    return WsSurface(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 6; i++) ...[
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: rowHeight),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: WsPalette.track,
                        borderRadius: BorderRadius.circular(WsShape.control),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FractionallySizedBox(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: 0.65,
                            child: Container(
                              height: 14,
                              decoration: BoxDecoration(
                                color: WsPalette.track,
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FractionallySizedBox(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: 0.45,
                            child: Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: WsPalette.track,
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!phone) ...[
                      const SizedBox(width: 12),
                      Container(
                        width: 92,
                        height: 28,
                        decoration: BoxDecoration(
                          color: WsPalette.track,
                          borderRadius: BorderRadius.circular(WsShape.pill),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (i < 5)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 56),
                child: Container(height: 1, color: WsPalette.border),
              ),
          ],
        ],
      ),
    );
  }
}

({String label, WsTone tone}) _resolveJobStatus(
  UiStrings t,
  List<ReferenceRecord> statuses,
  String code,
) {
  final record = referenceRecordFor(statuses, code);
  if (record != null) {
    final label =
        referenceLabelFor(record, strings: t) ??
        humanizeReferenceCode(record.code);
    return (label: label, tone: wsToneFromString(record.tone));
  }
  return (label: humanizeReferenceCode(code), tone: WsTone.neutral);
}
