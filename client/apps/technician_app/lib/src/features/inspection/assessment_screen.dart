import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_sheet.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';
import 'package:technician_app/src/features/inspection/fieldwork/fieldwork_evidence_viewer.dart';
import 'package:technician_app/src/features/inspection/finding_note.dart';
import 'package:technician_app/src/features/inspection/item_sheet_view.dart';
import 'package:technician_app/src/features/inspection/option_labels.dart';
import 'package:technician_app/src/features/inspection/photo_markup_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';
import 'package:technician_app/src/ui_helpers.dart';
import 'package:uuid/uuid.dart';

import '../jobs/queue/queue_model.dart';

/// One checklist item rendered as a 90% [PitDecisionSheet] over the dimmed
/// job board behind it.
class TechnicianItemPage extends ConsumerWidget {
  const TechnicianItemPage({
    required this.jobId,
    required this.itemCode,
    this.onClose,
    super.key,
  });

  final String jobId;
  final String itemCode;
  final VoidCallback? onClose;

  void _close(BuildContext context) {
    if (onClose != null) {
      onClose!();
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/jobs/${Uri.encodeComponent(jobId)}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final checklistAsync = ref.watch(technicianChecklistProvider(jobId));
    void handleClose() => _close(context);

    if (checklistAsync.isLoading && !checklistAsync.hasError) {
      return ItemSheetFrame(
        eyebrow: '',
        title: '',
        onClose: handleClose,
        footer: ItemSheetFooter(
          primaryLabel: t(TechnicianKeys.technicianItemClose),
          onPrimary: handleClose,
          readOnly: true,
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PitSkeleton(height: 24),
            SizedBox(height: 12),
            PitSkeleton(height: 72),
            SizedBox(height: 12),
            PitSkeleton(height: 72),
          ],
        ),
      );
    }

    if (checklistAsync.hasError && !checklistAsync.hasValue) {
      return ItemSheetFrame(
        eyebrow: '',
        title: t(TechnicianKeys.error),
        onClose: handleClose,
        footer: ItemSheetFooter(
          primaryLabel: t(TechnicianKeys.technicianItemClose),
          onPrimary: handleClose,
          readOnly: true,
        ),
        child: PitError(
          title: t(TechnicianKeys.error),
          body: t(TechnicianKeys.technicianItemLoadFailed),
          retryLabel: t(TechnicianKeys.retryAction),
          onRetry: () => ref.invalidate(technicianChecklistProvider(jobId)),
        ),
      );
    }

    final checklist = checklistAsync.value;
    final item = checklist?.item(itemCode);
    if (checklist == null || item == null) {
      return ItemSheetFrame(
        eyebrow: '',
        title: t(TechnicianKeys.technicianItemNotFoundTitle),
        onClose: handleClose,
        footer: ItemSheetFooter(
          primaryLabel: t(TechnicianKeys.technicianItemClose),
          onPrimary: handleClose,
          readOnly: true,
        ),
        child: PitEmpty(
          title: t(TechnicianKeys.technicianItemNotFoundTitle),
          body: t(TechnicianKeys.technicianItemNotFound),
        ),
      );
    }

    return _AssessmentSheetForm(
      key: ValueKey('$jobId-${item.itemCode}-${item.assessment?.version ?? 0}'),
      jobId: jobId,
      item: item,
      readOnly: verbFor(checklist.job) == QueueVerb.view,
      eyebrow: _eyebrow(
        checklist,
        item,
        Localizations.localeOf(context).languageCode,
        t,
      ),
      nextItemCode: _nextItem(checklist, item)?.itemCode,
      onClose: handleClose,
    );
  }

  String _eyebrow(
    Checklist checklist,
    ChecklistItem item,
    String language,
    UiStrings t,
  ) {
    final category = checklist.categories.firstWhere(
      (value) => value.code == item.categoryCode,
      orElse: () => Category(
        code: item.categoryCode,
        nameEn: item.categoryCode,
        nameAr: item.categoryCode,
        iconCode: null,
        sortOrder: 0,
      ),
    );
    return '${t(TechnicianKeys.technicianSessionItemOf, {'number': item.sortOrder, 'total': checklist.total}).toUpperCase()} · ${category.nameFor(language)}';
  }

  ChecklistItem? _nextItem(Checklist checklist, ChecklistItem current) {
    final ordered = _orderedItems(checklist);
    final index = ordered.indexWhere(
      (value) => value.itemCode == current.itemCode,
    );
    if (index < 0 || index >= ordered.length - 1) {
      return null;
    }
    return ordered[index + 1];
  }

  List<ChecklistItem> _orderedItems(Checklist checklist) {
    final categories = [...checklist.categories]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return <ChecklistItem>[
      for (final category in categories)
        ...[...checklist.itemsForCategory(category.code)]
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
    ];
  }
}

class _AssessmentSheetForm extends ConsumerStatefulWidget {
  const _AssessmentSheetForm({
    required this.jobId,
    required this.item,
    required this.eyebrow,
    required this.readOnly,
    required this.onClose,
    this.nextItemCode,
    super.key,
  });

  final String jobId;
  final ChecklistItem item;
  final String eyebrow;
  final bool readOnly;
  final String? nextItemCode;
  final VoidCallback onClose;

  @override
  ConsumerState<_AssessmentSheetForm> createState() =>
      _AssessmentSheetFormState();
}

class _AssessmentSheetFormState extends ConsumerState<_AssessmentSheetForm> {
  final _scrollController = ScrollController();
  final _score = TextEditingController();
  final _scoreFocus = FocusNode();
  final Map<String?, TextEditingController> _measurements = {};
  final Map<String?, FocusNode> _measurementFocuses = {};
  final Map<String, Map<String?, String>> _optionValues = {};
  final Map<String, Map<String?, Set<String>>> _multiValues = {};
  final Map<String, Map<String?, TextEditingController>> _fieldControllers = {};
  final Map<String, Map<String?, FocusNode>> _fieldFocusNodes = {};

  EvidenceCaptureService get _service =>
      ref.read(evidenceCaptureServiceProvider);
  late final EvidenceUploadQueue _queue;
  Map<String, ApiFieldError> _fieldErrors = {};
  String? _result;
  String? _error;

  bool _autoSaveArmed = false;
  ({Uint8List bytes, String caption})? _markCandidate;
  bool _markedPhoto = false;
  String? _activeSha;
  String? _uploadingSha;
  String? _failedSha;
  String? _evidenceError;
  bool _scoreManuallyEdited = false;
  bool _saving = false;
  bool _saved = false;
  bool _savedOffline = false;
  bool _showValidation = false;
  String? _suggestedResult;
  int? _suggestedScore;

  ChecklistItem get item => widget.item;
  String get jobId => widget.jobId;
  List<String?> get _measurementIndexes =>
      item.multiPoint ? item.multiPointIndexes.cast<String?>() : [null];

  @override
  void initState() {
    super.initState();
    _queue = EvidenceUploadQueue(
      api: ref.read(technicianApiProvider),
      store: ref.read(offlineStoreProvider),
      jobId: widget.jobId,
      itemCode: widget.item.itemCode,
      deviceId: DeviceIdentity.deviceId,
    )..state.addListener(_onQueueChanged);
    _result = item.assessment?.resultCode;
    _score.text = item.assessment?.score?.toString() ?? '';
    for (final index in _measurementIndexes) {
      final controller = TextEditingController();
      final value = _assessmentMeasurement(index);
      if (value != null) {
        controller.text = _formatNumber(value);
      }
      controller.addListener(_handleMeasurementChanged);
      _measurements[index] = controller;
      _measurementFocuses[index] = FocusNode();
    }
    for (final value in item.assessment?.issueValues ?? const <IssueValue>[]) {
      final field = item.field(value.fieldCode);
      if (field == null || value.fieldCode == 'MEASUREMENT') {
        continue;
      }
      if (value.optionValueCode != null) {
        if (_isMulti(field)) {
          _multiValues
              .putIfAbsent(field.fieldCode, () => {})
              .putIfAbsent(value.valueIndex, () => <String>{})
              .add(value.optionValueCode!);
        } else {
          final resolved = field.fieldCode == 'SEVERITY'
              ? _resolveSeverityOptionCode(field, value.optionValueCode!)
              : value.optionValueCode!;
          if (resolved != null) {
            _optionValues.putIfAbsent(
              field.fieldCode,
              () => {},
            )[value.valueIndex] = resolved;
          }
        }
      }
      if (value.numericValue != null || value.textValue != null) {
        final controller = _controller(field, value.valueIndex);
        controller.text = value.numericValue != null
            ? _formatNumber(value.numericValue!)
            : value.textValue ?? '';
      }
    }
    final savedSeverity = item.assessment?.severityCode;
    final severityField = item.field('SEVERITY');
    if (savedSeverity != null &&
        savedSeverity.isNotEmpty &&
        _severityCode() == null &&
        severityField != null) {
      final resolved = _resolveSeverityOptionCode(severityField, savedSeverity);
      if (resolved != null) {
        _optionValues.putIfAbsent('SEVERITY', () => {})[null] = resolved;
      }
    }
    // Never auto-select a result on mount or measurement change.
    _recomputeSuggestion(notify: false);
  }

  void _onIssueTextChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onQueueChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _queue.state.removeListener(_onQueueChanged);
    _queue.dispose();
    _scrollController.dispose();
    _score.dispose();
    _scoreFocus.dispose();
    for (final controller in _measurements.values) {
      controller.dispose();
    }
    for (final focus in _measurementFocuses.values) {
      focus.dispose();
    }
    for (final map in _fieldControllers.values) {
      for (final controller in map.values) {
        controller.dispose();
      }
    }
    for (final map in _fieldFocusNodes.values) {
      for (final focus in map.values) {
        focus.dispose();
      }
    }
    super.dispose();
  }

  double? _assessmentMeasurement(String? index) {
    for (final measurement in item.assessment?.measurements ?? const []) {
      if (measurement.fieldCode == 'MEASUREMENT' &&
          measurement.valueIndex == index) {
        return measurement.numericValue;
      }
    }
    return null;
  }

  String _formatNumber(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  double? _measurementFor(String? index) {
    final text = _measurements[index]?.text.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    return double.tryParse(text.replaceAll(',', '.'));
  }

  void _handleMeasurementChanged() {
    _autoSaveArmed = true;
    _recomputeSuggestion();
  }

  void _recomputeSuggestion({bool notify = true}) {
    final values = _measurementIndexes
        .map(_measurementFor)
        .whereType<double>()
        .toList(growable: false);
    final band = worstBandForValues(item, values);
    _suggestedResult = band?.resultCode;
    _suggestedScore = band?.defaultScore;
    if (!_scoreManuallyEdited && _result != null && band != null) {
      final score =
          scoreBandForResult(item, _result)?.defaultScore ?? band.defaultScore;
      _score.text = '$score';
    }
    if (notify && mounted) {
      setState(() {});
    }
  }

  void _selectResult(String code) {
    final changed = code != _result;
    setState(() {
      _result = code;
      _scoreManuallyEdited = false;
      if (changed) {
        _autoSaveArmed = true;
        _pruneStaleSelections();
      }
      final severityField = item.field('SEVERITY');
      if (severityField != null && _severityCode() == null) {
        final offered = _optionsFor(severityField);
        if (offered.length == 1) {
          _optionValues.putIfAbsent('SEVERITY', () => {})[null] =
              offered.first.code;
        }
      }
      final band = scoreBandForResult(item, code);
      if (band != null) {
        _score.text = '${band.defaultScore}';
      }
    });
  }

  void _useSuggestion() {
    if (_suggestedResult == null) {
      return;
    }
    _selectResult(_suggestedResult!);
  }

  bool _isMulti(IssueField field) =>
      field.inputType == 'MULTI_SELECT' ||
      field.allowMultiple ||
      field.options.length > 1 && field.inputType == 'MULTI_SELECT';

  bool _isIndexed(IssueField field) =>
      item.multiPoint &&
      (_isMulti(field) ||
          field.inputType == 'NUMBER' ||
          field.inputType == 'MULTI_SELECT' ||
          field.fieldCode == 'LOCATION');

  List<String?> _indexesFor(IssueField field) =>
      _isIndexed(field) ? item.multiPointIndexes.cast<String?>() : [null];

  void _pruneStaleSelections() {
    for (final field in item.issueFields) {
      final offered = _optionsFor(field).map((option) => option.code).toSet();
      for (final index in _indexesFor(field)) {
        final current = _optionValues[field.fieldCode]?[index];
        if (current != null &&
            current.isNotEmpty &&
            !offered.contains(current)) {
          _optionValues[field.fieldCode]!.remove(index);
        }
        _multiValues[field.fieldCode]?[index]?.retainAll(offered);
      }
    }
  }

  List<IssueOption> _optionsFor(IssueField field) {
    final options = field.options
        .where((option) => field.isAllowed(option.code))
        .toList(growable: false);
    if (field.fieldCode == 'SEVERITY') {
      const minor = {'MINOR', 'MODERATE'};
      const major = {'MAJOR', 'SAFETY_CRITICAL'};
      final Set<String>? wanted = _result == 'ATTENTION_RECOMMENDED'
          ? minor
          : _result == 'DEFECT_FOUND'
          ? major
          : null;
      if (wanted != null) {
        final filtered = options
            .where((option) => wanted.contains(option.code))
            .toList();
        if (filtered.isNotEmpty) {
          return filtered;
        }
      }
    }
    if (field.inputType == 'BOOLEAN' && options.isEmpty) {
      return const [
        IssueOption(code: 'YES', labelEn: '', labelAr: '', sortOrder: 0),
        IssueOption(code: 'NO', labelEn: '', labelAr: '', sortOrder: 1),
      ];
    }
    return options;
  }

  String _booleanLabel(UiStrings t, String code) =>
      code == 'YES' ? t(TechnicianKeys.commonYes) : t(TechnicianKeys.commonNo);

  bool _dependencySatisfied(IssueField field, String? index) {
    final parentCode = field.dependsOnFieldCode;
    if (parentCode == null || parentCode.isEmpty) {
      return true;
    }
    final parent = item.field(parentCode);
    if (parent == null) {
      return true;
    }
    final parentIndex = _isIndexed(parent) ? index : null;
    if (_isMulti(parent)) {
      return _multiValues[parentCode]?[parentIndex]?.contains(
            field.dependsOnValueCode,
          ) ??
          false;
    }
    return _optionValues[parentCode]?[parentIndex] == field.dependsOnValueCode;
  }

  bool _requiredFor(IssueField field) => field.requiredForStatuses.isEmpty
      ? field.required
      : field.requiredForStatuses.contains(_result);

  bool get _showIssueDetails {
    if (_result == null || _result!.isEmpty) {
      return true;
    }
    if (_result != 'NO_ISSUE_OBSERVED') {
      return true;
    }
    return item.issueFields.any(
      (field) => field.requiredForStatuses.contains('NO_ISSUE_OBSERVED'),
    );
  }

  bool _isMissing(IssueField field, String? index) {
    if (!_requiredFor(field)) {
      return false;
    }
    if (_isMulti(field)) {
      return _multiValues[field.fieldCode]?[index]?.isEmpty ?? true;
    }
    switch (field.inputType) {
      case 'NUMBER':
      case 'TEXT':
        return (_fieldControllers[field.fieldCode]?[index]?.text.trim() ?? '')
            .isEmpty;
      case 'BOOLEAN':
      case 'SELECT':
      case 'MULTI_SELECT':
        return (_optionValues[field.fieldCode]?[index] ?? '').isEmpty;
      default:
        return false;
    }
  }

  bool get _measurementRequired => item.measurementBands.isNotEmpty;
  bool get _measurementsComplete =>
      !_measurementRequired ||
      _measurementIndexes.every((index) => _measurementFor(index) != null);
  ScoreBand? get _selectedScoreBand => scoreBandForResult(item, _result);
  int? get _scoreValue => int.tryParse(_score.text.trim());
  bool get _scoreValid {
    final band = _selectedScoreBand;
    final value = _scoreValue;
    if (band == null || value == null) {
      return true;
    }
    return value >= band.minScore && value <= band.maxScore;
  }

  EvidenceRequirement get _evidenceRequirement =>
      EvidenceRequirement.forResult(item, _result);

  bool _evidenceSatisfied(List<Evidence> evidence) {
    final requirement = _evidenceRequirement;
    final photos = evidence.where((e) => e.isPhoto).length;
    final videos = evidence.where((e) => e.isVideo).length;
    final documents = evidence.where((e) => e.isDocument).length;
    return photos >= requirement.minPhotos &&
        videos >= requirement.minVideos &&
        (!requirement.requiresDocument || documents > 0);
  }

  Future<void> _flushQueuedEvidence() async {
    if (_queue.isBusy) {
      return;
    }
    final report = await ref.read(syncServiceProvider).syncAll();
    ref.invalidate(syncQueueStatusProvider);
    if (!mounted) {
      return;
    }
    if (report.synced > 0 || report.conflicts > 0) {
      _invalidateEvidence();
    }
  }

  bool _formValid(List<Evidence> evidence) {
    if (_result == null || _result!.isEmpty) {
      return false;
    }
    if (!_measurementsComplete || !_scoreValid) {
      return false;
    }
    if (!_evidenceSatisfied(evidence)) {
      return false;
    }
    for (final field in item.issueFields) {
      if (field.fieldCode == 'MEASUREMENT' ||
          (field.inputType == 'TEXT' && !field.allowFreeText)) {
        continue;
      }
      for (final index in _indexesFor(field)) {
        if (!_dependencySatisfied(field, index)) {
          continue;
        }
        if (_isMissing(field, index)) {
          return false;
        }
      }
    }
    return true;
  }

  String _validationError(UiStrings t, List<Evidence> evidence) {
    if (_result == null || _result!.isEmpty) {
      return t(TechnicianKeys.technicianIssueFieldRequired);
    }
    if (!_measurementsComplete) {
      return t(TechnicianKeys.technicianMeasurementRequired);
    }
    if (!_scoreValid) {
      return t(TechnicianKeys.technicianScoreOutOfRange);
    }
    if (!_evidenceSatisfied(evidence)) {
      return t(TechnicianKeys.technicianSessionEvidenceRequired);
    }
    return t(TechnicianKeys.technicianIssueFieldRequired);
  }

  void _focusFirstInvalid() {
    if (!_measurementsComplete) {
      for (final index in _measurementIndexes) {
        if (_measurementFor(index) == null) {
          _measurementFocuses[index]?.requestFocus();
          return;
        }
      }
    }
    if (!_scoreValid) {
      _scoreFocus.requestFocus();
      return;
    }
    for (final field in item.issueFields) {
      if (field.fieldCode == 'MEASUREMENT' ||
          (field.inputType == 'TEXT' && !field.allowFreeText)) {
        continue;
      }
      for (final index in _indexesFor(field)) {
        if (!_dependencySatisfied(field, index)) {
          continue;
        }
        if ((field.inputType == 'NUMBER' || field.inputType == 'TEXT') &&
            _isMissing(field, index)) {
          _focusNodeFor(field, index).requestFocus();
          return;
        }
      }
    }
  }

  TextEditingController _controller(IssueField field, String? index) {
    return _fieldControllers
        .putIfAbsent(field.fieldCode, () => {})
        .putIfAbsent(index, () {
          final ctrl = TextEditingController();
          ctrl.addListener(_onIssueTextChanged);
          return ctrl;
        });
  }

  FocusNode _focusNodeFor(IssueField field, String? index) {
    return _fieldFocusNodes
        .putIfAbsent(field.fieldCode, () => {})
        .putIfAbsent(index, () => FocusNode());
  }

  Future<void> _save(
    List<Evidence> evidence, {
    bool advance = false,
    bool silent = false,
  }) async {
    if (_saving) {
      return;
    }
    final t = UiStrings.of(context);
    setState(() {
      _showValidation = true;
      _error = null;
      _fieldErrors = {};
    });
    if (!_formValid(evidence)) {
      setState(() => _error = _validationError(t, evidence));
      if (!silent) {
        _focusFirstInvalid();
      }
      return;
    }
    final request = AssessmentRequest(
      baseVersion: item.assessment?.version ?? 0,
      clientRevision: DateTime.now().millisecondsSinceEpoch,
      resultCode: _result!,
      score: _scoreValue,
      severityCode: _severityCode(),
      notesEn: null,
      notesAr: null,
      issueValues: _issueValues(),
      measurements: _measurementsPayload(),
    );
    setState(() => _saving = true);
    try {
      await ref
          .read(technicianApiProvider)
          .saveAssessment(
            jobId,
            item.itemCode,
            request,
            idempotencyKey: const Uuid().v7(),
          );
      ref.invalidate(technicianChecklistProvider(jobId));
      ref.invalidate(technicianSummaryProvider(jobId));
      ref.invalidate(technicianJobSummaryProvider(jobId));
      ref.invalidate(technicianJobPageProvider);
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _saved = true;
        _savedOffline = false;
      });
      if (advance) {
        _advanceToNext();
      }
    } on Object catch (failure) {
      if (!mounted) {
        return;
      }
      if (isNetworkFailure(failure)) {
        await _queueOffline(request);
        if (!mounted) {
          return;
        }
        setState(() {
          _saving = false;
          _saved = true;
          _savedOffline = true;
        });
        if (advance) {
          _advanceToNext();
        }
      } else {
        final fields = fieldErrorsByCode(failure);
        final lang = Localizations.localeOf(context).languageCode;
        final messages = fields.values
            .map((error) => error.messageFor(lang))
            .where((message) => message.isNotEmpty)
            .toList(growable: false);
        setState(() {
          _saving = false;
          _fieldErrors = fields;
          _error = messages.isEmpty
              ? t(TechnicianKeys.commonActionFailed)
              : messages.join('\n');
        });
      }
    }
  }

  void _advanceToNext() {
    if (!mounted) {
      return;
    }
    final next = widget.nextItemCode;
    if (next == null) {
      widget.onClose();
      return;
    }
    context.pushReplacement(
      '/jobs/${widget.jobId}/items/${Uri.encodeComponent(next)}',
    );
  }

  Future<void> _queueOffline(AssessmentRequest request) async {
    final store = ref.read(offlineStoreProvider);
    await store.saveCleanAssessmentLocally(
      jobId: jobId,
      itemCode: item.itemCode,
      request: request,
      assessment: {
        'itemCode': item.itemCode,
        'resultCode': request.resultCode,
        'score': request.score,
        'severityCode': request.severityCode,
        'notesEn': request.notesEn,
        'notesAr': request.notesAr,
        'state': 'LOCAL_ONLY',
        'clientRevision': request.clientRevision,
        'serverRevision': 0,
        'version': request.baseVersion,
        'issueValues': request.issueValues
            .map((value) => value.toJson())
            .toList(growable: false),
        'measurements': request.measurements
            .map((value) => value.toJson())
            .toList(growable: false),
        'evidence': const <dynamic>[],
      },
      idempotencyKey: 'assessment-${item.itemCode}-${request.clientRevision}',
    );
    ref.invalidate(syncQueueStatusProvider);
  }

  String? _resolveSeverityOptionCode(IssueField field, String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    for (final option in field.options) {
      if (option.code == trimmed) {
        return option.code;
      }
    }
    String normalize(String value) => value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]+'), '_');
    final target = normalize(trimmed);
    for (final option in field.options) {
      if (normalize(option.code) == target ||
          normalize(option.labelEn) == target ||
          normalize(option.labelAr) == target) {
        return option.code;
      }
    }
    final tokens = target.split('_').where((t) => t.isNotEmpty).toSet();
    for (final option in field.options) {
      if (tokens.contains(normalize(option.code))) {
        return option.code;
      }
    }
    return null;
  }

  String? _severityCode() {
    final field = item.field('SEVERITY');
    if (field == null) {
      return null;
    }
    if (_isMulti(field)) {
      for (final values
          in _multiValues[field.fieldCode]?.values ?? const <Set<String>>[]) {
        if (values.isNotEmpty) {
          return values.first;
        }
      }
    }
    for (final value
        in _optionValues[field.fieldCode]?.values ?? const <String>[]) {
      if (value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  String? _severityLabel(UiStrings t, String language) {
    final code = _severityCode();
    final field = item.field('SEVERITY');
    if (code == null || field == null) {
      return null;
    }
    for (final option in field.options) {
      if (option.code == code) {
        return issueOptionLabel(t, option, language);
      }
    }
    return null;
  }

  List<IssueValue> _issueValues() {
    final values = <IssueValue>[];
    for (final field in item.issueFields) {
      if (field.fieldCode == 'MEASUREMENT') {
        continue;
      }
      if (field.inputType == 'TEXT' && !field.allowFreeText) {
        continue;
      }
      for (final index in _indexesFor(field)) {
        if (!_dependencySatisfied(field, index)) {
          continue;
        }
        if (_isMulti(field)) {
          for (final code
              in _multiValues[field.fieldCode]?[index] ?? const {}) {
            values.add(
              IssueValue(
                fieldCode: field.fieldCode,
                valueIndex: index,
                optionValueCode: code,
                numericValue: null,
                unitCode: null,
                textValue: null,
              ),
            );
          }
          continue;
        }
        final controller = _fieldControllers[field.fieldCode]?[index];
        switch (field.inputType) {
          case 'NUMBER':
            final number = double.tryParse(
              controller?.text.trim().replaceAll(',', '.') ?? '',
            );
            if (number != null) {
              values.add(
                IssueValue(
                  fieldCode: field.fieldCode,
                  valueIndex: index,
                  optionValueCode: null,
                  numericValue: number,
                  unitCode: field.unitSetCode,
                  textValue: null,
                ),
              );
            }
          case 'TEXT':
            final text = controller?.text.trim() ?? '';
            if (text.isNotEmpty) {
              values.add(
                IssueValue(
                  fieldCode: field.fieldCode,
                  valueIndex: index,
                  optionValueCode: null,
                  numericValue: null,
                  unitCode: null,
                  textValue: text,
                ),
              );
            }
          default:
            final code = _optionValues[field.fieldCode]?[index] ?? '';
            if (code.isNotEmpty) {
              values.add(
                IssueValue(
                  fieldCode: field.fieldCode,
                  valueIndex: index,
                  optionValueCode: code,
                  numericValue: null,
                  unitCode: null,
                  textValue: null,
                ),
              );
            }
        }
      }
    }
    return values;
  }

  List<Measurement> _measurementsPayload() {
    final values = <Measurement>[];
    final unit = item.measurementUnit;
    for (final index in _measurementIndexes) {
      final value = _measurementFor(index);
      if (value != null) {
        values.add(
          Measurement(
            fieldCode: 'MEASUREMENT',
            valueIndex: index,
            numericValue: value,
            unitCode: unit,
          ),
        );
      }
    }
    return values;
  }

  Future<void> _captureEvidence(
    String type,
    List<ReferenceRecord> evidenceTypes,
  ) async {
    final t = UiStrings.of(context);
    if (_queue.isBusy) {
      return;
    }
    final request = await showEvidenceCaptureSheet(
      context,
      evidenceTypes: evidenceTypes,
      evidenceType: type,
    );
    if (!mounted || request == null) {
      return;
    }
    setState(() {
      _evidenceError = null;
      _failedSha = null;
    });
    _queue.markCapturing(type);
    try {
      final existing = await _existingSha256();
      final CapturedEvidence? captured = switch (type) {
        'PHOTO' => await _service.capturePhoto(source: request.source),
        'VIDEO' => await _service.recordVideo(
          source: request.source,
          existingSha256: existing,
        ),
        _ => await _service.pickDocument(),
      };
      if (captured == null) {
        _queue.clearCapturing();
        return;
      }
      _activeSha = sha256Hex(captured.bytes);
      _uploadingSha = _activeSha;
      final result = await _queue.enqueue(
        captured,
        captionEn: null,
        captionAr: null,
        existingSha256: existing,
      );
      if (!mounted) {
        return;
      }
      await _handleEvidenceResult(result);
      if (type == 'PHOTO' &&
          (result.outcome == EvidenceUploadOutcome.uploaded ||
              result.outcome == EvidenceUploadOutcome.queued)) {
        if (!mounted) {
          return;
        }
        setState(() {
          _markCandidate = (bytes: captured.bytes, caption: '');
          _markedPhoto = false;
        });
      }
    } on EvidenceCaptureException catch (error) {
      _queue.clearCapturing();
      if (!mounted) {
        return;
      }
      setState(() => _evidenceError = _evidenceFailureLabel(t, error.failure));
    } on Object catch (error) {
      _queue.clearCapturing();
      if (!mounted) {
        return;
      }
      setState(() => _evidenceError = _serverEvidenceError(t, error));
    }
  }

  Future<List<String>> _existingSha256() async {
    final evidence =
        ref
            .read(
              technicianEvidenceListProvider((
                jobId: jobId,
                itemCode: item.itemCode,
              )),
            )
            .value ??
        const <Evidence>[];
    final local = await ref
        .read(offlineStoreProvider)
        .evidenceForItem(jobId, item.itemCode);
    return <String>[
      ...evidence.map((value) => value.sha256).whereType<String>(),
      ...local
          .where((value) => value.state != 'RECEIVED')
          .map((value) => value.sha256),
    ];
  }

  Future<void> _handleEvidenceResult(EvidenceUploadResult result) async {
    final t = UiStrings.of(context);
    switch (result.outcome) {
      case EvidenceUploadOutcome.uploaded:
        _uploadingSha = null;
        _autoSaveArmed = true;
        _invalidateEvidence();
      case EvidenceUploadOutcome.queued:
        _uploadingSha = null;
        _autoSaveArmed = true;
        _invalidateEvidence();
        ref.invalidate(syncQueueStatusProvider);
      case EvidenceUploadOutcome.invalid:
        _uploadingSha = null;
        _failedSha = _activeSha;
        setState(
          () => _evidenceError = _evidenceFailureLabel(t, result.failure!),
        );
      case EvidenceUploadOutcome.failed:
        _uploadingSha = null;
        _failedSha = _activeSha;
        setState(() => _evidenceError = _serverEvidenceError(t, result.error!));
      case EvidenceUploadOutcome.cancelled:
        _uploadingSha = null;
    }
  }

  void _invalidateEvidence() {
    ref.invalidate(
      technicianEvidenceListProvider((jobId: jobId, itemCode: item.itemCode)),
    );
    ref.invalidate(technicianSummaryProvider(jobId));
    ref.invalidate(syncQueueStatusProvider);
  }

  Future<void> _retryEvidence() async {
    _failedSha = null;
    _uploadingSha = _activeSha;
    final result = await _queue.retryLast();
    if (!mounted) {
      return;
    }
    await _handleEvidenceResult(result);
  }

  void _cancelEvidence() {
    _queue.cancel();
  }

  String _evidenceFailureLabel(UiStrings t, EvidenceValidationFailure failure) {
    return switch (failure) {
      EvidenceValidationFailure.tooShort => t(
        TechnicianKeys.technicianVideoTooShort,
      ),
      EvidenceValidationFailure.tooLong => t(
        TechnicianKeys.technicianVideoTooLong,
      ),
      EvidenceValidationFailure.tooLarge => t(
        TechnicianKeys.technicianFileTooLarge,
      ),
      EvidenceValidationFailure.resolutionTooLow => t(
        TechnicianKeys.technicianPhotoResolutionTooLow,
      ),
      EvidenceValidationFailure.unsupportedPhotoType => t(
        TechnicianKeys.technicianPhotoTypeUnsupported,
      ),
      EvidenceValidationFailure.unsupportedVideoType => t(
        TechnicianKeys.technicianVideoTypeUnsupported,
      ),
      EvidenceValidationFailure.unsupportedDocumentType => t(
        TechnicianKeys.technicianDocumentTypeUnsupported,
      ),
      EvidenceValidationFailure.cameraRequired => t(
        TechnicianKeys.technicianCameraRequired,
      ),
      EvidenceValidationFailure.durationUnavailable => t(
        TechnicianKeys.technicianVideoDurationUnavailable,
      ),
      EvidenceValidationFailure.duplicate => t(
        TechnicianKeys.technicianEvidenceDuplicate,
      ),
      EvidenceValidationFailure.empty ||
      EvidenceValidationFailure.invalidHash ||
      EvidenceValidationFailure.unsupportedType => t(
        TechnicianKeys.technicianEvidenceFailed,
      ),
    };
  }

  String _serverEvidenceError(UiStrings t, Object error) {
    if (error is AppFailure && error.code == 'DUPLICATE_EVIDENCE') {
      return t(TechnicianKeys.technicianEvidenceDuplicate);
    }
    final fields = fieldErrorsByCode(error);
    final lang = Localizations.localeOf(context).languageCode;
    final message = fields.values
        .map((value) => value.messageFor(lang))
        .where((value) => value.isNotEmpty)
        .join('\n');
    return message.isEmpty
        ? t(TechnicianKeys.technicianEvidenceFailed)
        : message;
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final language = Localizations.localeOf(context).languageCode;
    ref.listen<AsyncValue<bool>>(connectivityProvider, (previous, next) {
      if (next.value == true && previous?.value != true) {
        _flushQueuedEvidence();
      }
    });
    final evidenceAsync = ref.watch(
      technicianEvidenceListProvider((jobId: jobId, itemCode: item.itemCode)),
    );
    final resultRecords = ref.watch(enumsProvider('result')).value;
    final evidenceTypes = ref.watch(enumsProvider('evidence-type')).value;
    final evidence = evidenceAsync.asData?.value ?? const <Evidence>[];
    final requirement = _evidenceRequirement;
    final photos = evidence.where((value) => value.isPhoto).length;
    final videos = evidence.where((value) => value.isVideo).length;
    final documents = evidence.where((value) => value.isDocument).length;
    final upload = _queue.state.value;
    final readOnly = widget.readOnly;

    if (!readOnly &&
        !_saving &&
        _autoSaveArmed &&
        _result != null &&
        _formValid(evidence)) {
      _autoSaveArmed = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        final fresh =
            ref
                .read(
                  technicianEvidenceListProvider((
                    jobId: jobId,
                    itemCode: item.itemCode,
                  )),
                )
                .value ??
            evidence;
        _save(fresh, silent: true);
      });
    }

    const primaryCodes = [
      'NO_ISSUE_OBSERVED',
      'ATTENTION_RECOMMENDED',
      'DEFECT_FOUND',
    ];
    final primary = [
      for (final code in primaryCodes)
        if (item.resultOptions.contains(code)) code,
    ];
    final rest = [
      for (final code in item.resultOptions)
        if (!primaryCodes.contains(code)) code,
    ];
    ItemResultOptionView viewFor(String code) => ItemResultOptionView(
      code: code,
      label: resultLabel(resultRecords, code),
      tone: resultTone(resultRecords, code),
    );

    final evidenceZone = ItemEvidenceSection(
      photos: photos,
      minPhotos: requirement.minPhotos,
      videos: videos,
      minVideos: requirement.minVideos,
      documents: documents,
      minDocuments: requirement.requiresDocument ? 1 : 0,
      strip: evidence.isEmpty
          ? null
          : ItemEvidenceStrip(
              items: evidence,
              upload: upload,
              uploadingSha: _uploadingSha,
              failedSha: _failedSha,
              interactive: !readOnly,
              onOpen: _openEvidence,
              onDelete: _confirmDeleteEvidence,
              loadBytes: _evidenceBytes,
            ),
      onCapturePhoto: () =>
          _captureEvidence('PHOTO', evidenceTypes ?? const []),
      onCaptureVideo: () =>
          _captureEvidence('VIDEO', evidenceTypes ?? const []),
      onCaptureDocument: requirement.requiresDocument
          ? () => _captureEvidence('DOCUMENT', evidenceTypes ?? const [])
          : null,
      interactive: !readOnly,
      busy: _queue.isBusy,
      progress: upload.progress,
      progressLabel: upload.stage == EvidenceUploadStage.capturing
          ? t(TechnicianKeys.technicianEvidenceStateCapturing)
          : t(TechnicianKeys.technicianEvidenceUploading, {
              'type': evidenceTypeLabel(evidenceTypes, upload.type ?? 'PHOTO'),
            }),
      onCancel: _cancelEvidence,
      failed:
          upload.stage == EvidenceUploadStage.failed && upload.failure == null,
      onRetry: _retryEvidence,
      error: _evidenceError,
      queued: upload.stage == EvidenceUploadStage.queued,
    );

    final instruction = item.instructionFor(language);
    final spec = item.standardSpecFor(language);

    final bodyChildren = <Widget>[
      if (instruction != null && instruction.isNotEmpty) ...[
        Text(
          instruction,
          style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
        ),
        SizedBox(height: pit.space.s8),
      ],
      if (spec != null && spec.isNotEmpty) ...[
        Text(
          spec,
          style: pit.type.meta.copyWith(color: pit.colors.ink2),
        ),
        SizedBox(height: pit.space.s8),
      ],
      if (item.safetyCritical) ...[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: PitPill(
            label: t(TechnicianKeys.technicianSafetyCritical),
            tone: PitTone.critical,
            icon: Icons.warning_amber_rounded,
            dense: true,
          ),
        ),
        SizedBox(height: pit.space.s16),
      ] else
        SizedBox(height: pit.space.s8),
      if (readOnly) ...[
        _readOnlySection(t, language, resultRecords),
        SizedBox(height: pit.space.s20),
        evidenceZone,
      ] else ...[
        ItemResultList(
          primary: [for (final code in primary) viewFor(code)],
          rest: [for (final code in rest) viewFor(code)],
          selected: _result,
          moreOptionsLabel: t(TechnicianKeys.technicianItemMoreOptions),
          onSelect: _selectResult,
          trailingPillLabel: _result == 'DEFECT_FOUND'
              ? _severityLabel(t, language)
              : null,
          error: _fieldErrors['resultCode']?.messageFor(language),
        ),
        if (_suggestedResult != null && _suggestedResult != _result) ...[
          SizedBox(height: pit.space.s12),
          PitNote(
            key: const Key('item-sheet-suggestion-note'),
            tone: PitTone.info,
            message:
                '${t(TechnicianKeys.technicianSuggestedResult)}: '
                '${resultLabel(resultRecords, _suggestedResult!)}'
                '${_suggestedScore == null ? '' : ' · ${t(TechnicianKeys.technicianItemScore)} $_suggestedScore'}',
            action: PitButton(
              key: const Key('item-sheet-use-suggestion'),
              label: t(TechnicianKeys.technicianItemUseSuggestion),
              variant: PitButtonVariant.text,
              onPressed: _useSuggestion,
            ),
          ),
        ],
        if (_error != null) ...[
          SizedBox(height: pit.space.s12),
          PitNote(
            key: const Key('item-sheet-error-note'),
            tone: PitTone.danger,
            icon: Icons.error_outline_rounded,
            message: _error!,
          ),
        ],
        if (_saved) ...[
          SizedBox(height: pit.space.s12),
          PitNote(
            key: const Key('item-sheet-saved-note'),
            tone: PitTone.success,
            icon: Icons.check_circle_outline,
            message: _savedOffline
                ? t(TechnicianKeys.technicianItemOfflineSaved)
                : t(TechnicianKeys.technicianItemSavedInline),
          ),
        ],
        if (_measurementZone(t) case final measurementWidget?) ...[
          SizedBox(height: pit.space.s20),
          measurementWidget,
        ],
        if (item.issueFields.isNotEmpty && _showIssueDetails) ...[
          SizedBox(height: pit.space.s20),
          ItemIssueDetails(
            title: t(TechnicianKeys.technicianIssueDetails),
            item: item,
            result: _result,
            language: language,
            fieldErrors: _fieldErrors,
            showValidation: _showValidation,
            optionValues: _optionValues,
            multiValues: _multiValues,
            controllers: _fieldControllers,
            focusNodes: _fieldFocusNodes,
            dependencySatisfied: _dependencySatisfied,
            indexesFor: _indexesFor,
            isMulti: _isMulti,
            optionsFor: _optionsFor,
            requiredFor: _requiredFor,
            missing: _isMissing,
            onOptionChanged: (field, index, code) {
              _autoSaveArmed = true;
              setState(() {
                _optionValues.putIfAbsent(field.fieldCode, () => {})[index] =
                    code;
              });
            },
            onMultiChanged: (field, index, code, selected) {
              _autoSaveArmed = true;
              setState(() {
                final map = _multiValues.putIfAbsent(field.fieldCode, () => {});
                final values = map.putIfAbsent(index, () => <String>{});
                if (selected) {
                  values.add(code);
                } else {
                  values.remove(code);
                }
              });
            },
            controllerFor: _controller,
            focusNodeFor: _focusNodeFor,
            booleanLabel: _booleanLabel,
            enabled: !_saving,
          ),
        ],
        if (_composeCurrentReportLine(t, language) case final reportLine
            when reportLine.isNotEmpty) ...[
          SizedBox(height: pit.space.s16),
          _reportLinePreview(t, language, reportLine),
        ],
        SizedBox(height: pit.space.s20),
        evidenceZone,
        if (_result == 'DEFECT_FOUND' && photos > 0) ...[
          SizedBox(height: pit.space.s12),
          ItemMarkPrompt(
            defect: true,
            marked: _markedPhoto,
            onMark: _markCandidate != null
                ? _markCandidateDamage
                : () {
                    final firstPhoto = evidence.firstWhere((e) => e.isPhoto);
                    _openEvidence(firstPhoto);
                  },
          ),
        ],
      ],
    ];

    return ItemSheetFrame(
      eyebrow: widget.eyebrow,
      title: item.labelFor(language),
      onClose: widget.onClose,
      scrollController: _scrollController,
      footer: ItemSheetFooter(
        readOnly: readOnly,
        saving: _saving && !readOnly,
        skipLabel: readOnly ? null : t(TechnicianKeys.technicianItemSkip),
        onSkip: readOnly ? null : _advanceToNext,
        primaryLabel: readOnly
            ? t(TechnicianKeys.technicianItemClose)
            : t(TechnicianKeys.technicianItemSaveNext),
        onPrimary: readOnly
            ? widget.onClose
            : () => _save(evidence, advance: true),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: bodyChildren,
      ),
    );
  }

  Map<String, String> _segmentLabels(UiStrings t) => {
    'ISSUE_TYPE': t(TechnicianKeys.technicianSegmentIssueType),
    'LOCATION': t(TechnicianKeys.technicianSegmentLocation),
    'COMPONENT': t(TechnicianKeys.technicianSegmentComponent),
    'CONDITION': t(TechnicianKeys.technicianSegmentCondition),
    'CAUSE': t(TechnicianKeys.technicianSegmentCause),
    'ACTION': t(TechnicianKeys.technicianSegmentAction),
    'URGENCY': t(TechnicianKeys.technicianSegmentUrgency),
    'DTC_COUNT': t(TechnicianKeys.technicianSegmentDtcCount),
    'DTC_CODE': t(TechnicianKeys.technicianSegmentDtcCode),
  };

  String _composeCurrentReportLine(UiStrings t, String language) {
    final values = <FindingNoteValue>[];
    for (final field in item.issueFields) {
      if (field.fieldCode == 'MEASUREMENT' || field.fieldCode == 'SEVERITY') {
        continue;
      }
      final options = _optionsFor(field);
      for (final index in _indexesFor(field)) {
        if (!_dependencySatisfied(field, index)) {
          continue;
        }
        if (field.inputType == 'SELECT' && !field.allowMultiple) {
          final code = _optionValues[field.fieldCode]?[index];
          if (code != null && code.isNotEmpty) {
            IssueOption? match;
            for (final o in options) {
              if (o.code == code) {
                match = o;
                break;
              }
            }
            values.add(
              FindingNoteValue(
                fieldCode: field.fieldCode,
                label: field.labelFor(language),
                valueIndex: index,
                optionCode: code,
                optionLabel: match == null
                    ? code
                    : issueOptionLabel(t, match, language),
                sortOrder: field.sortOrder,
              ),
            );
          }
        } else if (field.inputType == 'MULTI_SELECT' ||
            (field.inputType == 'SELECT' && field.allowMultiple)) {
          final codes = _multiValues[field.fieldCode]?[index];
          if (codes != null) {
            for (final code in codes) {
              IssueOption? match;
              for (final o in options) {
                if (o.code == code) {
                  match = o;
                  break;
                }
              }
              values.add(
                FindingNoteValue(
                  fieldCode: field.fieldCode,
                  label: field.labelFor(language),
                  valueIndex: index,
                  optionCode: code,
                  optionLabel: match == null
                      ? code
                      : issueOptionLabel(t, match, language),
                  sortOrder: field.sortOrder,
                ),
              );
            }
          }
        } else if (field.inputType == 'NUMBER' || field.inputType == 'TEXT') {
          final raw = _fieldControllers[field.fieldCode]?[index]?.text.trim();
          if (raw != null && raw.isNotEmpty) {
            values.add(
              FindingNoteValue(
                fieldCode: field.fieldCode,
                label: field.labelFor(language),
                valueIndex: index,
                numericValue: field.inputType == 'NUMBER'
                    ? num.tryParse(raw)
                    : null,
                textValue: field.inputType == 'TEXT' ? raw : null,
                sortOrder: field.sortOrder,
              ),
            );
          }
        }
      }
    }
    return composeFindingNote(
      language: language,
      resultCode: _result,
      values: values,
      standardLabels: _segmentLabels(t),
    );
  }

  Widget _reportLinePreview(UiStrings t, String language, String line) {
    final pit = context.pit;
    final isAr = language == 'ar';
    return Container(
      key: const Key('item-sheet-report-line'),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: pit.space.s12,
        vertical: pit.space.s12,
      ),
      decoration: BoxDecoration(
        color: pit.colors.canvas,
        borderRadius: BorderRadius.circular(PitTokens.radiusControl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t(TechnicianKeys.technicianReportLine),
            style: pit.type.meta.copyWith(
              color: pit.colors.ink2,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: pit.space.s4),
          Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: Text(
              line,
              style: pit.type.bodySm.copyWith(color: pit.colors.ink),
            ),
          ),
          SizedBox(height: pit.space.s4),
          Text(
            t(TechnicianKeys.technicianReportLineHint),
            style: pit.type.meta.copyWith(color: pit.colors.ink3),
          ),
        ],
      ),
    );
  }

  Widget? _measurementZone(UiStrings t) {
    final pit = context.pit;
    final language = Localizations.localeOf(context).languageCode;
    final fields = <Widget>[];
    if (item.measurementUnit != null || item.measurementBands.isNotEmpty) {
      for (final index in _measurementIndexes) {
        fields.add(
          PitField(
            key: ValueKey<String>('item-measurement-${index ?? 'single'}'),
            controller: _measurements[index]!,
            focusNode: _measurementFocuses[index],
            label: index == null
                ? t(TechnicianKeys.technicianMeasurement)
                : '${t(TechnicianKeys.technicianMeasurement)} · $index',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            helper: _measurementUnit,
            enabled: !_saving,
            error:
                _showValidation &&
                    _measurementRequired &&
                    _measurementFor(index) == null
                ? t(TechnicianKeys.technicianMeasurementRequired)
                : _measurementError(index, language),
          ),
        );
        fields.add(SizedBox(height: pit.space.s12));
      }
    }
    final band = _selectedScoreBand;
    if (band != null) {
      fields.add(
        PitField(
          key: const Key('item-score-field'),
          controller: _score,
          focusNode: _scoreFocus,
          label: t(TechnicianKeys.technicianItemScore),
          keyboardType: TextInputType.number,
          enabled: !_saving,
          helper: t(TechnicianKeys.technicianScoreHint, {
            'min': band.minScore,
            'max': band.maxScore,
          }),
          error: !_scoreValid
              ? t(TechnicianKeys.technicianScoreOutOfRange, {
                  'min': band.minScore,
                  'max': band.maxScore,
                })
              : _fieldErrors['score']?.messageFor(language),
        ),
      );
      fields.add(SizedBox(height: pit.space.s12));
    }
    if (fields.isEmpty) {
      return null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [...fields]..removeLast(),
    );
  }

  Widget _readOnlySection(
    UiStrings t,
    String language,
    List<ReferenceRecord>? resultRecords,
  ) {
    final pit = context.pit;
    final kvRows = _readOnlyValues(t, language);
    final resLabel = _result == null
        ? t(TechnicianKeys.notChecked)
        : resultLabel(resultRecords, _result!);
    var rawTone = resultTone(resultRecords, _result);
    if (rawTone == StatusTone.neutral && _result != null) {
      rawTone = switch (_result) {
        'NO_ISSUE_OBSERVED' || 'PASS' => StatusTone.success,
        'ATTENTION_RECOMMENDED' || 'ADVISORY' => StatusTone.warning,
        'DEFECT_FOUND' || 'FAIL' => StatusTone.danger,
        _ => rawTone,
      };
    }
    final resTone = _mapStatusTone(rawTone);
    final serverLine = item.assessment?.reportLine?.trim() ?? '';
    final reportLine = serverLine.isNotEmpty
        ? serverLine
        : _composeCurrentReportLine(t, language);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t(TechnicianKeys.technicianResult),
                      style: pit.type.meta,
                    ),
                  ),
                  PitPill(label: resLabel, tone: resTone),
                ],
              ),
              if (kvRows.isNotEmpty) ...[
                SizedBox(height: pit.space.s12),
                const PitDivider(),
                SizedBox(height: pit.space.s12),
                for (var i = 0; i < kvRows.length; i++) ...[
                  PitKeyValue(label: kvRows[i].label, value: kvRows[i].value),
                  if (i < kvRows.length - 1) SizedBox(height: pit.space.s8),
                ],
              ],
            ],
          ),
        ),
        if (reportLine.isNotEmpty) ...[
          SizedBox(height: pit.space.s12),
          _reportLinePreview(t, language, reportLine),
        ],
      ],
    );
  }

  PitTone _mapStatusTone(StatusTone tone) {
    return switch (tone) {
      StatusTone.success => PitTone.success,
      StatusTone.warning => PitTone.warning,
      StatusTone.danger => PitTone.danger,
      StatusTone.critical => PitTone.critical,
      StatusTone.info => PitTone.info,
      StatusTone.neutral => PitTone.neutral,
    };
  }

  List<({String label, String value})> _readOnlyValues(
    UiStrings t,
    String language,
  ) {
    final values = <({String label, String value})>[];
    if (item.measurementUnit != null || item.measurementBands.isNotEmpty) {
      for (final index in _measurementIndexes) {
        final measurement = _measurementFor(index);
        if (measurement == null) {
          continue;
        }
        final unit = _measurementUnit;
        values.add((
          label: index == null
              ? t(TechnicianKeys.technicianMeasurement)
              : '${t(TechnicianKeys.technicianMeasurement)} · $index',
          value:
              '${_formatNumber(measurement)}${unit == null ? '' : ' $unit'}',
        ));
      }
    }
    final score = _score.text.trim();
    if (score.isNotEmpty) {
      values.add((label: t(TechnicianKeys.technicianItemScore), value: score));
    }
    for (final field in item.issueFields) {
      if (field.fieldCode == 'MEASUREMENT' ||
          (field.inputType == 'TEXT' && !field.allowFreeText)) {
        continue;
      }
      final options = _optionsFor(field);
      for (final index in _indexesFor(field)) {
        if (!_dependencySatisfied(field, index)) {
          continue;
        }
        if (_isMulti(field)) {
          final selected =
              _multiValues[field.fieldCode]?[index] ?? const <String>{};
          if (selected.isEmpty) {
            continue;
          }
          final labels = <String>[
            for (final option in options)
              if (selected.contains(option.code))
                issueOptionLabel(t, option, language),
          ];
          values.add((
            label: index == null
                ? field.labelFor(language)
                : '${field.labelFor(language)} · $index',
            value: labels.join(', '),
          ));
          continue;
        }
        switch (field.inputType) {
          case 'NUMBER':
            final text =
                _fieldControllers[field.fieldCode]?[index]?.text.trim() ?? '';
            if (text.isEmpty) {
              continue;
            }
            final unit = field.unitSetCode;
            values.add((
              label: index == null
                  ? field.labelFor(language)
                  : '${field.labelFor(language)} · $index',
              value: '$text${unit == null ? '' : ' $unit'}',
            ));
          case 'TEXT':
            final text =
                _fieldControllers[field.fieldCode]?[index]?.text.trim() ?? '';
            if (text.isEmpty) {
              continue;
            }
            values.add((
              label: index == null
                  ? field.labelFor(language)
                  : '${field.labelFor(language)} · $index',
              value: text,
            ));
          default:
            final code = _optionValues[field.fieldCode]?[index] ?? '';
            if (code.isEmpty) {
              continue;
            }
            IssueOption? match;
            for (final option in options) {
              if (option.code == code) {
                match = option;
                break;
              }
            }
            values.add((
              label: index == null
                  ? field.labelFor(language)
                  : '${field.labelFor(language)} · $index',
              value: match == null ? code : issueOptionLabel(t, match, language),
            ));
        }
      }
    }
    return values;
  }

  Future<void> _markCandidateDamage() async {
    final candidate = _markCandidate;
    if (candidate == null || _queue.isBusy) {
      return;
    }
    setState(() {
      _evidenceError = null;
    });
    final language = Localizations.localeOf(context).languageCode;
    try {
      final marked = await Navigator.of(context).push<MarkedPhoto>(
        MaterialPageRoute(
          builder: (_) => PhotoMarkupPage(
            photoBytes: candidate.bytes,
            title: item.labelFor(language),
          ),
        ),
      );
      if (marked == null || !mounted) {
        return;
      }
      setState(() => _markedPhoto = true);
      await _enqueueMarked(
        marked.bytes,
        marked.width,
        marked.height,
        candidate.caption,
      );
    } on Object catch (error) {
      _queue.clearCapturing();
      if (!mounted) {
        return;
      }
      setState(
        () =>
            _evidenceError = _serverEvidenceError(UiStrings.of(context), error),
      );
    }
  }

  Future<void> _confirmDeleteEvidence(Evidence evidence) async {
    final t = UiStrings.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: t(TechnicianKeys.technicianDeleteEvidence),
      message: t(TechnicianKeys.technicianDeleteEvidenceBody),
      confirmLabel: t(TechnicianKeys.delete),
      cancelLabel: MaterialLocalizations.of(context).cancelButtonLabel,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      if (evidence.id.startsWith('local-')) {
        await ref
            .read(offlineStoreProvider)
            .deleteLocalEvidence(evidence.id.substring('local-'.length));
      } else {
        await ref
            .read(technicianApiProvider)
            .deleteEvidence(jobId, evidence.itemCode, evidence.id);
      }
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _evidenceError = _serverEvidenceError(t, error));
      return;
    }
    _invalidateEvidence();
  }

  Future<Uint8List?> _evidenceBytes(Evidence evidence) async {
    try {
      if (evidence.id.startsWith('local-')) {
        final local = await ref
            .read(offlineStoreProvider)
            .evidenceForItem(jobId, evidence.itemCode);
        final id = evidence.id.substring('local-'.length);
        for (final row in local) {
          if (row.id == id) {
            return row.bytes;
          }
        }
        return null;
      }
      final bytes = await ref
          .read(technicianApiProvider)
          .evidenceContent(jobId, evidence.itemCode, evidence.id);
      return Uint8List.fromList(bytes);
    } on Object {
      return null;
    }
  }

  Future<void> _openEvidence(Evidence evidence) async {
    if (!evidence.isPhoto || widget.readOnly) {
      await showEvidenceViewer(
        context,
        evidence,
        onDelete: widget.readOnly
            ? null
            : () => _confirmDeleteEvidence(evidence),
      );
      return;
    }
    final bytes = await _evidenceBytes(evidence);
    if (!mounted) {
      return;
    }
    if (bytes == null) {
      setState(
        () => _evidenceError = UiStrings.of(context)(
          TechnicianKeys.commonLoadFailed,
        ),
      );
      return;
    }
    final language = Localizations.localeOf(context).languageCode;
    final marked = await Navigator.of(context).push<MarkedPhoto>(
      MaterialPageRoute(
        builder: (_) =>
            PhotoMarkupPage(photoBytes: bytes, title: item.labelFor(language)),
      ),
    );
    if (marked == null || !mounted) {
      return;
    }
    setState(() => _markedPhoto = true);
    await _enqueueMarked(
      marked.bytes,
      marked.width,
      marked.height,
      evidence.captionFor(language) ?? '',
    );
  }

  Future<void> _enqueueMarked(
    Uint8List bytes,
    int? width,
    int? height,
    String baseCaption,
  ) async {
    final t = UiStrings.of(context);
    _queue.markCapturing('PHOTO');
    _activeSha = sha256Hex(bytes);
    _uploadingSha = _activeSha;
    _failedSha = null;
    try {
      final existing = await _existingSha256();
      final caption = baseCaption.isEmpty
          ? t(TechnicianKeys.technicianMarkupCaption)
          : '$baseCaption · ${t(TechnicianKeys.technicianMarkupCaption)}';
      final captured = CapturedEvidence(
        type: 'PHOTO',
        bytes: bytes,
        mime: 'image/jpeg',
        capturedAt: DateTime.now().toUtc().toIso8601String(),
        captureSource: 'CAMERA',
        width: width,
        height: height,
      );
      final result = await _queue.enqueue(
        captured,
        captionEn: caption,
        captionAr: null,
        existingSha256: existing,
      );
      if (!mounted) {
        return;
      }
      await _handleEvidenceResult(result);
    } on Object catch (error) {
      _queue.clearCapturing();
      if (!mounted) {
        return;
      }
      setState(() {
        _uploadingSha = null;
        _failedSha = _activeSha;
        _evidenceError = _serverEvidenceError(t, error);
      });
    }
  }

  String? get _measurementUnit {
    if (item.measurementUnit != null) {
      return item.measurementUnit;
    }
    for (final band in item.measurementBands) {
      if (band.unitCode != null) {
        return band.unitCode;
      }
    }
    return null;
  }

  String? _measurementError(String? index, String language) {
    final value = _measurementFor(index);
    if (value == null) {
      return null;
    }
    final band = item.bandForValue(value);
    if (band == null) {
      return null;
    }
    return _fieldErrors['MEASUREMENT']?.messageFor(language);
  }
}
