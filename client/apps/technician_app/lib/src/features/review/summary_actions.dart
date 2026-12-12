part of 'summary_page.dart';

extension _SummaryActions on _TechnicianSummaryPageState {
  VoidCallback? _openFor(Blocker blocker) {
    if (technicianBlockerRoute(widget.jobId, blocker) == null) {
      return null;
    }
    return () => _openBlocker(blocker);
  }

  bool _isSignature(Blocker blocker) => blocker.code == 'SIGNATURE_MISSING';

  bool _isSync(Blocker blocker) => blocker.code == 'SYNC_CONFLICT';

  Blocker? _signatureBlocker(List<Blocker> blockers) {
    for (final blocker in blockers) {
      if (_isSignature(blocker)) {
        return blocker;
      }
    }
    return null;
  }

  Future<void> _openSync(List<SyncConflictRecord> conflicts) async {
    final conflictId = conflicts.firstOrNull?.id.trim() ?? '';
    final route = conflictId.isNotEmpty
        ? '/sync/conflicts/${Uri.encodeComponent(conflictId)}'
        : '/sync';
    await context.push(route);
    if (!mounted) return;
    ref.invalidate(technicianConflictsProvider(widget.jobId));
    ref.invalidate(technicianChecklistProvider(widget.jobId));
    ref.invalidate(technicianSummaryProvider(widget.jobId));
    ref.invalidate(technicianReviewProvider(widget.jobId));
  }

  Future<void> _openSignature() async {
    await context.push('/jobs/${widget.jobId}/signature');
    if (!mounted) return;
    ref.invalidate(technicianSummaryProvider(widget.jobId));
    ref.invalidate(technicianReviewProvider(widget.jobId));
  }

  Future<void> _openItem(ChecklistItem item) async {
    await context.push(
      '/jobs/${widget.jobId}/items/${Uri.encodeComponent(item.itemCode)}',
    );
    if (!mounted) {
      return;
    }
    ref.invalidate(technicianSummaryProvider(widget.jobId));
    ref.invalidate(technicianReviewProvider(widget.jobId));
    ref.invalidate(technicianChecklistProvider(widget.jobId));
  }

  List<Blocker> _merge(List<Blocker> a, List<Blocker> b, List<Blocker> c) {
    final seen = <String>{};
    final merged = <Blocker>[];
    for (final blocker in [...a, ...b, ...c]) {
      final key = switch (blocker.code) {
        'SIGNATURE_MISSING' || 'SYNC_CONFLICT' => blocker.code,
        _ => '${blocker.code}|${blocker.itemCode}',
      };
      if (seen.add(key)) {
        merged.add(blocker);
      }
    }
    return merged;
  }

  Future<void> _openBlocker(Blocker blocker) async {
    final route = technicianBlockerRoute(widget.jobId, blocker);
    if (route == null) {
      return;
    }
    await context.push(route);
    if (!mounted) {
      return;
    }
    ref.invalidate(technicianSummaryProvider(widget.jobId));
    ref.invalidate(technicianReviewProvider(widget.jobId));
    ref.invalidate(technicianChecklistProvider(widget.jobId));
  }

  Future<void> _complete() async {
    if (_completing) return;
    final t = UiStrings.of(context);
    _setSummaryState(() {
      _completing = true;
      _error = null;
    });
    try {
      final fresh = await ref.read(technicianApiProvider).summary(widget.jobId);
      if (!mounted) {
        return;
      }
      if (fresh.blockers.isNotEmpty) {
        _setSummaryState(() {
          _completing = false;
          _completeBlockers = fresh.blockers;
          _error = t(TechnicianKeys.technicianCompleteBlocked);
        });
        return;
      }
      final request = CompleteRequest(
        clientRevision: DateTime.now().millisecondsSinceEpoch,
      );
      final result = await ref
          .read(technicianApiProvider)
          .completeJob(widget.jobId, request, idempotencyKey: _completionKey);
      if (!mounted) {
        return;
      }
      if (result.blockers.isNotEmpty) {
        _setSummaryState(() {
          _completing = false;
          _completeBlockers = result.blockers;
          _error = t(TechnicianKeys.technicianCompleteBlocked);
        });
        return;
      }
      ref.invalidate(technicianSummaryProvider(widget.jobId));
      ref.invalidate(technicianReviewProvider(widget.jobId));
      ref.invalidate(technicianJobSummaryProvider(widget.jobId));
      ref.invalidate(technicianJobPageProvider);
      _setSummaryState(() => _completing = false);
      context.go('/jobs/${widget.jobId}/completed');
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      final fields = ApiFieldError.fromFailure(error);
      if (fields.isNotEmpty) {
        _setSummaryState(() {
          _completing = false;
          _completeBlockers = fields
              .map(
                (value) => Blocker(
                  code: value.code,
                  itemCode: value.field == value.code ? null : value.field,
                  messageEn: value.messageEn,
                  messageAr: value.messageAr,
                ),
              )
              .toList(growable: false);
          _error = t(TechnicianKeys.technicianCompleteBlocked);
        });
        return;
      }
      _setSummaryState(() {
        _completing = false;
        _error = t(TechnicianKeys.commonActionFailed);
      });
    }
  }
}
