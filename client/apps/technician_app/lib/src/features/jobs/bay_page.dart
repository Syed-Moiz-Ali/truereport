import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'bay_filter_sheet.dart';
import 'bay_format.dart';
import 'bay_board_body.dart';
import 'bay_top_bar.dart';
import 'bay_view_data.dart';
import 'local_jobs_section.dart';
import 'new_job/new_job_providers.dart';
import 'queue/jobs_queue_format.dart';
import 'queue/queue_model.dart';

/// Bay Home (`/jobs`): LIVE card, shift counts, paginated board (T2).
class TechnicianBayPage extends ConsumerStatefulWidget {
  const TechnicianBayPage({super.key, this.now});

  final DateTime? now;

  @override
  ConsumerState<TechnicianBayPage> createState() => _TechnicianBayPageState();
}

class _TechnicianBayPageState extends ConsumerState<TechnicianBayPage> {
  static const int _pageSize = 20;
  static const double _loadMoreThreshold = 200;
  static const double _boardMaxWidth = 1120;

  final ScrollController _scroll = ScrollController();

  int _highestPage = 0;
  int _totalPages = 1;
  bool _loadingMore = false;
  bool _loadMoreError = false;
  BayDayFilter _day = BayDayFilter.today;
  String _status = '';
  String _search = '';
  bool _expandedLater = false;
  bool _doneExpanded = false;

  final List<JobSummary> _accumulated = <JobSummary>[];
  final Set<String> _seenIds = <String>{};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  TechnicianJobsQuery _queryFor(int page) =>
      (page: page, size: _pageSize, status: _status.isEmpty ? null : _status);

  void _onScroll() {
    if (!_scroll.hasClients || _loadingMore) return;
    if (_highestPage + 1 >= _totalPages) return;
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - _loadMoreThreshold) {
      _loadNextPage();
    }
  }

  Future<void> _loadNextPage() async {
    if (_loadingMore || _highestPage + 1 >= _totalPages) return;
    final nextPage = _highestPage + 1;
    setState(() {
      _loadingMore = true;
      _loadMoreError = false;
    });
    try {
      final result = await ref.read(
        technicianJobPageProvider(_queryFor(nextPage)).future,
      );
      if (!mounted) return;
      setState(() {
        _highestPage = nextPage;
        _totalPages = result.totalPages;
        _appendUnique(result.items);
        _loadingMore = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _loadMoreError = true;
      });
    }
  }

  void _appendUnique(List<JobSummary> items) {
    for (final job in items) {
      if (_seenIds.add(job.id)) {
        _accumulated.add(job);
      }
    }
  }

  void _resetPagination() {
    _highestPage = 0;
    _totalPages = 1;
    _loadingMore = false;
    _loadMoreError = false;
    _expandedLater = false;
    _doneExpanded = false;
    _accumulated.clear();
    _seenIds.clear();
  }

  Future<void> _refresh() async {
    _resetPagination();
    ref
      ..invalidate(technicianJobPageProvider)
      ..invalidate(syncQueueStatusProvider);
    await ref.read(technicianJobPageProvider(_queryFor(0)).future);
  }

  Future<void> _openFilters(List<ReferenceRecord> statuses) async {
    final result = await showBayFilterSheet(
      context,
      initialDay: _day,
      initialStatus: _status,
      initialSearch: _search,
      statuses: statuses,
      hasMorePages: _highestPage + 1 < _totalPages,
    );
    if (result == null || !mounted) return;
    final statusChanged = result.status != _status;
    setState(() {
      _day = result.day;
      _status = result.status;
      _search = result.search;
      if (statusChanged) _resetPagination();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final locale = Localizations.localeOf(context).toString();
    final now = widget.now ?? DateTime.now();

    // Background template refresh (founder 2026-12-10); failures swallowed.
    ref.watch(templatePrefetchProvider);

    ref.listen<AsyncValue<bool>>(connectivityProvider, (previous, next) {
      if (next.value == true && previous?.value == false) {
        ref.read(syncServiceProvider).syncAll(respectBackoff: true).then((_) {
          ref
            ..invalidate(syncQueueStatusProvider)
            ..invalidate(pendingOperationsProvider)
            ..invalidate(technicianJobPageProvider);
        });
      }
    });

    final page0Async = ref.watch(technicianJobPageProvider(_queryFor(0)));
    final statusesAsync = ref.watch(statusesProvider('job'));
    final statuses = statusesAsync.asData?.value ?? const <ReferenceRecord>[];
    final online = ref.watch(connectivityProvider).value ?? true;

    final page0 = page0Async.asData?.value;
    if (page0 != null && _accumulated.isEmpty && _highestPage == 0) {
      _totalPages = page0.totalPages;
      _appendUnique(page0.items);
    }

    final allLoaded = _accumulated.isNotEmpty
        ? _accumulated
        : (page0?.items ?? const <JobSummary>[]);

    final term = _search.trim().toLowerCase();
    final searched = allLoaded.where((j) => bayMatchesSearch(j, term)).toList();
    final buckets = groupJobs(searched, now: now);
    final focus = nowJob(buckets.visible, now: now);

    final dayCars = switch (_day) {
      BayDayFilter.today => [...buckets.now, ...buckets.today],
      BayDayFilter.upcoming => buckets.upcoming,
      BayDayFilter.unfinished => buckets.unfinished,
      BayDayFilter.doneToday => buckets.doneToday,
    };

    final gridCars =
        dayCars
            .where((j) => j.id != focus?.id || _day == BayDayFilter.doneToday)
            .toList()
          ..sort((a, b) {
            final ma = queueMoment(a);
            final mb = queueMoment(b);
            if (ma == null && mb == null) return 0;
            if (ma == null) return 1;
            if (mb == null) return -1;
            return ma.compareTo(mb);
          });

    final activeFilterCount =
        (_day != BayDayFilter.today ? 1 : 0) +
        (_status.isNotEmpty ? 1 : 0) +
        (_search.trim().isNotEmpty ? 1 : 0);
    final filterActive = activeFilterCount > 0;
    final emptyQueue = page0 != null && page0.items.isEmpty;
    final noMatches =
        !emptyQueue &&
        page0 != null &&
        gridCars.isEmpty &&
        focus == null &&
        filterActive;
    final loading =
        page0Async.isLoading && !page0Async.hasError && page0 == null;

    final isDoneView = _day == BayDayFilter.doneToday;
    final view = deriveBayViewData(
      t: t,
      buckets: buckets,
      focus: focus,
      gridCars: gridCars,
      statuses: statuses,
      statusesReady: statusesAsync.hasValue,
      isDoneView: isDoneView,
      syncStates: ref.watch(jobSyncStatesProvider),
    );
    final liveData = view.liveData;
    final nextUpCar = view.nextUpCar;
    final laterCars = view.laterCars;
    final doneCars = view.doneCars;
    final kpiJobs = view.kpiJobs;
    final kpiDone = view.kpiDone;
    final kpiLeft = view.kpiLeft;
    final kpiOverdue = view.kpiOverdue;
    final session = ref.watch(authControllerProvider).value;
    final sessionName = session?.user.displayName;
    final workshopName = session?.memberships.firstOrNull?.workshopName;
    final unread = ref.watch(technicianInboxProvider).asData?.value.unread ?? 0;

    final width = MediaQuery.sizeOf(context).width;
    final boardBottom = width >= TorqueTokens.bpExpanded
        ? TorqueTokens.s24
        : TorqueTokens.dockHeight + 44 + TorqueTokens.s16;
    final bottomInset = boardBottom + MediaQuery.paddingOf(context).bottom;

    return Column(
      children: [
        BayShiftHeader(
          title: t(TechnicianKeys.technicianBayTitle),
          technicianName: sessionName,
          workshopName: workshopName,
          dateLabel: bayDateLabel(now, locale),
          filterTooltip: t(TechnicianKeys.technicianBayFilterTitle),
          notificationsTooltip: t(TechnicianKeys.jobsNotificationsTitle),
          filterCount: activeFilterCount,
          unreadCount: unread,
          kpiLoading: loading,
          jobsLabel: t(TechnicianKeys.technicianBayKpiJobs),
          jobsCount: kpiJobs,
          doneLabel: t(TechnicianKeys.technicianBayKpiDone),
          doneCount: kpiDone,
          leftLabel: t(TechnicianKeys.technicianBayKpiLeft),
          leftCount: kpiLeft,
          overdueLabel: t(TechnicianKeys.technicianBayKpiOverdue),
          overdueCount: kpiOverdue,
          onFilter: () => _openFilters(statuses),
          onNotifications: () => context.push('/inbox'),
          onNewJob: () => context.push('/jobs/new'),
        ),
        if (!online && !loading)
          Container(
            width: double.infinity,
            color: TorquePalette.surfaceMuted,
            padding: const EdgeInsetsDirectional.fromSTEB(
              TorqueTokens.s16,
              TorqueTokens.s8,
              TorqueTokens.s16,
              TorqueTokens.s8,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 16,
                  color: TorquePalette.muted,
                ),
                const SizedBox(width: TorqueTokens.s8),
                Flexible(
                  child: Text(
                    t(TechnicianKeys.offlineBanner),
                    style: type.meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            color: TorquePalette.accent,
            onRefresh: _refresh,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                BayLocalJobsSliver(
                  onOpenJob: (id) => context.push('/jobs/$id'),
                ),
                SliverPadding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    width >= TorqueTokens.bpTablet
                        ? TorqueTokens.s24
                        : TorqueTokens.s16,
                    TorqueTokens.s16,
                    width >= TorqueTokens.bpTablet
                        ? TorqueTokens.s24
                        : TorqueTokens.s16,
                    bottomInset,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _boardMaxWidth,
                        ),
                        child: BayBoardBody(
                          loading: loading,
                          page0Error: page0Async.hasError,
                          emptyQueue: emptyQueue,
                          noMatches: noMatches,
                          liveData: liveData,
                          nextUpCar: nextUpCar,
                          laterCars: laterCars,
                          doneCars: doneCars,
                          doneSummaryLabel: doneCars.isEmpty
                              ? null
                              : t(TechnicianKeys.technicianBayDoneRow, {
                                  'count': '${doneCars.length}',
                                }),
                          doneExpanded: _doneExpanded,
                          expandedLater: _expandedLater,
                          laterTitle: switch (_day) {
                            BayDayFilter.today => t(
                              TechnicianKeys.technicianBayLaterToday,
                            ),
                            BayDayFilter.upcoming => t(
                              TechnicianKeys.technicianQueueSectionUpcoming,
                            ),
                            BayDayFilter.unfinished => t(
                              TechnicianKeys.technicianQueueSectionUnfinished,
                            ),
                            BayDayFilter.doneToday => t(
                              TechnicianKeys.technicianBayDoneToday,
                            ),
                          },
                          isDoneView: isDoneView,
                          loadingMore: _loadingMore,
                          loadMoreErrorText: _loadMoreError
                              ? t(TechnicianKeys.genericError)
                              : null,
                          footerText: bayJobsCountLabel(t, kpiJobs),
                          onOpenJob: (id) => context.push('/jobs/$id'),
                          onRefresh: _refresh,
                          onCreateJob: () => context.push('/jobs/new'),
                          onClearFilters: () => setState(() {
                            _day = BayDayFilter.today;
                            _status = '';
                            _search = '';
                            _resetPagination();
                          }),
                          onToggleDone: () =>
                              setState(() => _doneExpanded = !_doneExpanded),
                          onExpandLater: () =>
                              setState(() => _expandedLater = true),
                          onRetryLoadMore: _loadNextPage,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
