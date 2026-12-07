import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/bay_board.dart';
import 'package:technician_app/src/features/jobs/bay_filter_sheet.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/features/jobs/queue/queue_model.dart';
import 'package:technician_app/src/features/profile/notification_inbox_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/reference_ui.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Bay Home (`/jobs`): one LIVE car tile, shift counts, and a 2/3-column board
/// of upcoming car tiles with infinite pagination (20 per page).
class TechnicianBayPage extends ConsumerStatefulWidget {
  const TechnicianBayPage({super.key, this.now});

  /// Pinned clock for deterministic tests and screenshots.
  final DateTime? now;

  @override
  ConsumerState<TechnicianBayPage> createState() => _TechnicianBayPageState();
}

class _TechnicianBayPageState extends ConsumerState<TechnicianBayPage> {
  static const int _pageSize = 20;
  static const double _loadMoreThreshold = 200;

  final ScrollController _scroll = ScrollController();

  int _highestPage = 0;
  int _totalPages = 1;
  bool _loadingMore = false;
  bool _loadMoreError = false;
  BayDayFilter _day = BayDayFilter.today;
  String _status = '';
  String _search = '';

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

  TechnicianJobsQuery _queryFor(int page) => (
        page: page,
        size: _pageSize,
        status: _status.isEmpty ? null : _status,
      );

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

  bool _matchesSearch(JobSummary job, String term) {
    if (term.isEmpty) return true;
    return job.reference.toLowerCase().contains(term) ||
        job.vehicleMake.toLowerCase().contains(term) ||
        job.vehicleModel.toLowerCase().contains(term) ||
        (job.vehiclePlate ?? '').toLowerCase().contains(term) ||
        job.customerName.toLowerCase().contains(term);
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final now = widget.now ?? DateTime.now();

    ref.listen<AsyncValue<bool>>(connectivityProvider, (previous, next) {
      if (next.value == true && previous?.value == false) {
        ref.read(syncServiceProvider).syncAll().then((_) {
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
    final searched = allLoaded.where((j) => _matchesSearch(j, term)).toList();
    final buckets = groupJobs(searched, now: now);
    final focus = nowJob(buckets.visible, now: now);

    final dayCars = switch (_day) {
      BayDayFilter.today => [...buckets.now, ...buckets.today],
      BayDayFilter.upcoming => buckets.upcoming,
      BayDayFilter.unfinished => buckets.unfinished,
      BayDayFilter.doneToday => buckets.doneToday,
    };

    final gridCars = dayCars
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

    final filterActive =
        _day != BayDayFilter.today || _status.isNotEmpty || _search.isNotEmpty;
    final emptyQueue = page0 != null && page0.items.isEmpty;
    final noMatches = !emptyQueue &&
        page0 != null &&
        gridCars.isEmpty &&
        focus == null &&
        filterActive;

    final liveData = focus == null
        ? null
        : BayLiveCarData(
            id: focus.id,
            statusLabel: focus.status == 'IN_PROGRESS'
                ? t(TechnicianKeys.technicianBayLive)
                : t(TechnicianKeys.technicianBayNext),
            time: _shortTime(focus),
            vehicle: queueVehicleLabel(focus),
            plate: focus.vehiclePlate ?? focus.reference,
            customer: focus.customerName,
            jobRef: focus.reference,
            done: focus.completedItems,
            total: focus.totalItems,
            progressText: t(TechnicianKeys.technicianBayItemsOf, {
              'done': '${focus.completedItems}',
              'total': '${focus.totalItems}',
            }),
            actionLabel: verbFor(focus) == QueueVerb.start
                ? t(TechnicianKeys.start)
                : t(TechnicianKeys.technicianDeckContinueAction),
          );

    final compactCars = gridCars
        .map(
          (job) => BayCompactCarData(
            id: job.id,
            time: _shortTime(job),
            vehicle: queueVehicleLabel(job),
            plate: job.vehiclePlate ?? job.reference,
            statusLabel: statusesAsync.hasValue
                ? referenceStatusCodeLabel(
                    statuses,
                    job.status,
                    strings: t,
                  )
                : '—',
            statusTone: isDoneJob(job)
                ? PitTone.success
                : (job.status == 'IN_PROGRESS'
                    ? PitTone.info
                    : PitTone.neutral),
            progressText: t(TechnicianKeys.technicianBayItemsOf, {
              'done': '${job.completedItems}',
              'total': '${job.totalItems}',
            }),
          ),
        )
        .toList();

    final toStart = compactCars
        .where((c) => c.statusTone == PitTone.neutral)
        .length;
    final inProg = (liveData != null ? 1 : 0) +
        compactCars.where((c) => c.statusTone == PitTone.info).length;
    final doneCount = buckets.doneToday.length;

    final summaryLine = [
      t(TechnicianKeys.technicianBayToStart, {'count': '$toStart'}),
      t(TechnicianKeys.technicianBayInProgress, {'count': '$inProg'}),
      t(TechnicianKeys.technicianBayDone, {'count': '$doneCount'}),
    ].join(' · ');

    return BayBoard(
      title: t(TechnicianKeys.technicianBayTitle),
      dateLabel: queueDateFormat(now, locale),
      filterTooltip: t(TechnicianKeys.technicianBayFilterTitle),
      notificationsTooltip: t(TechnicianKeys.jobsNotificationsTitle),
      filterActive: filterActive,
      onFilter: () => _openFilters(statuses),
      onNotifications: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NotificationInboxPage(),
        ),
      ),
      onRefresh: _refresh,
      scrollController: _scroll,
      loading: page0Async.isLoading && !page0Async.hasError && page0 == null,
      loadingMore: _loadingMore,
      loadMoreError: _loadMoreError,
      onRetryLoadMore: _loadNextPage,
      toStartCount: toStart,
      inProgressCount: inProg,
      doneCount: doneCount,
      shiftSummaryLine: summaryLine,
      toStartLabel: t(TechnicianKeys.technicianBayToStartLabel),
      inProgressLabel: t(TechnicianKeys.technicianBayInProgressLabel),
      doneLabel: t(TechnicianKeys.technicianBayDoneLabel),
      todayLabel: t(TechnicianKeys.technicianQueueSectionToday),
      sectionTitle: t(TechnicianKeys.technicianBayLaterToday),
      sectionMeta: t(
        TechnicianKeys.technicianBayJobsCount,
        {'count': '${compactCars.length}'},
      ),
      doneRowLabel: t(
        TechnicianKeys.technicianBayDoneRow,
        {'count': '$doneCount'},
      ),
      cars: compactCars,
      liveCar: liveData,
      offlineMessage: online ? null : t(TechnicianKeys.offlineBanner),
      emptyTitle: emptyQueue
          ? t(TechnicianKeys.technicianBayNoCar)
          : (noMatches ? t(TechnicianKeys.technicianBayNoResults) : null),
      emptyBody: emptyQueue
          ? t(TechnicianKeys.technicianBayEmptyBody)
          : (noMatches ? t(TechnicianKeys.technicianNoJobsBody) : null),
      emptyActionLabel: emptyQueue
          ? t(TechnicianKeys.refresh)
          : (noMatches ? t(TechnicianKeys.technicianBayClear) : null),
      onEmptyAction: emptyQueue
          ? _refresh
          : (noMatches
              ? () => setState(() {
                    _day = BayDayFilter.today;
                    _status = '';
                    _search = '';
                    _resetPagination();
                  })
              : null),
      errorTitle: page0Async.hasError ? t(TechnicianKeys.error) : null,
      errorBody: page0Async.hasError ? t(TechnicianKeys.genericError) : null,
      errorRetryLabel: t(TechnicianKeys.retryAction),
      onRetry: _refresh,
      onOpenJob: (id) => context.push('/jobs/$id'),
      onDoneTodayTap: () => setState(() => _day = BayDayFilter.doneToday),
    );
  }

  String _shortTime(JobSummary job) {
    final m = queueMoment(job);
    if (m == null) return '';
    final hh = m.hour.toString().padLeft(2, '0');
    final mm = m.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
