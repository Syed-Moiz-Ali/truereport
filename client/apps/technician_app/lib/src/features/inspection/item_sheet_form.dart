import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';
import 'item_evidence_actions.dart';
import 'item_form_services.dart';
import 'item_payload.dart';
import 'item_readonly_section.dart';
import 'item_save_bar.dart';
import 'item_sheet_body.dart';
import 'item_sheet_frame.dart';
import 'item_validation.dart';

/// Stateful host for one item assessment (T4): text controllers,
/// evidence queue/actions, auto-save triggers and navigation.
/// Behaviour ported 1:1 from the legacy form state.
class ItemSheetForm extends ConsumerStatefulWidget {
  const ItemSheetForm({
    required this.jobId,
    required this.item,
    required this.eyebrow,
    required this.readOnly,
    required this.onClose,
    this.nextItemCode,
    this.progressValue,
    super.key,
  });

  final String jobId;
  final ChecklistItem item;
  final String eyebrow;
  final bool readOnly;
  final String? nextItemCode;
  final double? progressValue;
  final VoidCallback onClose;

  @override
  ConsumerState<ItemSheetForm> createState() => _ItemSheetFormState();
}

class _ItemSheetFormState extends ConsumerState<ItemSheetForm> {
  final _scrollController = ScrollController();
  final _score = TextEditingController();
  final _scoreFocus = FocusNode();
  final Map<String?, TextEditingController> _measurements = {};
  final Map<String?, FocusNode> _measurementFocuses = {};
  final Map<String, Map<String?, TextEditingController>> _fieldControllers = {};
  final Map<String, Map<String?, FocusNode>> _fieldFocusNodes = {};
  final _notes = TextEditingController();
  final _notesFocus = FocusNode();
  String? _notesLanguage;

  late final EvidenceUploadQueue _queue;
  late final ItemAssessmentController _controller;
  late final ItemEvidenceActions _actions;
  bool _showValidation = false;
  String? _errorText;
  String? _evidenceError;
  bool _notesSeeded = false;
  String? _evidenceSignature;

  ChecklistItem get item => widget.item;
  String get jobId => widget.jobId;

  @override
  void initState() {
    super.initState();
    _controller = seedItemAssessmentController(
      item: widget.item,
      readOnly: widget.readOnly,
      saver: (request, key) =>
          saveAssessmentRemote(ref, jobId, item.itemCode, request, key),
      queuer: (request) =>
          queueAssessmentOffline(ref, jobId, item.itemCode, request),
    );
    _queue = EvidenceUploadQueue(
      api: ref.read(technicianApiProvider),
      store: ref.read(offlineStoreProvider),
      jobId: widget.jobId,
      itemCode: widget.item.itemCode,
      deviceId: DeviceIdentity.deviceId,
    )..state.addListener(_onQueueChanged);
    _actions = ItemEvidenceActions(
      contextOf: () => context,
      ref: ref,
      queue: _queue,
      controller: _controller,
      jobId: jobId,
      item: item,
      onChanged: () {
        if (mounted) setState(() {});
      },
      isMounted: () => mounted,
      setEvidenceError: (message) {
        if (mounted) setState(() => _evidenceError = message);
      },
      readOnly: widget.readOnly,
    );
    _score.text = _controller.score?.toString() ?? '';
    _score.addListener(_onScoreChanged);
    for (final index in _controller.measurementIndexes) {
      final controller = TextEditingController();
      final value = _controller.measurements[index];
      if (value != null) {
        controller.text = formatItemNumber(value);
      }
      controller.addListener(() => _onMeasurementChanged(index));
      _measurements[index] = controller;
      _measurementFocuses[index] = FocusNode();
    }
  }

  bool _syncingNotes = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (!_notesSeeded) {
      _notesSeeded = true;
      _notesLanguage = language;
      _controller.noteLanguage = language;
      _notes.text = _controller.currentNote;
      _notes.addListener(_onNotesChanged);
    } else if (_notesLanguage != language) {
      // Locale switched: re-seed from the other slot (never during
      // build — the text listener would setState mid-build).
      _notesLanguage = language;
      _controller.noteLanguage = language;
      _syncingNotes = true;
      _notes.text = _controller.currentNote;
      _syncingNotes = false;
    }
  }

  void _onNotesChanged() {
    if (_syncingNotes) {
      return;
    }
    _controller.setCurrentNote(_notes.text);
    if (mounted) setState(() {});
  }

  void _onScoreChanged() {
    _controller.setScore(int.tryParse(_score.text.trim()));
    if (mounted) setState(() {});
  }

  void _onMeasurementChanged(String? index) {
    final text = _measurements[index]?.text.trim() ?? '';
    final value = text.isEmpty
        ? null
        : double.tryParse(text.replaceAll(',', '.'));
    _controller.setMeasurement(index, value);
    final scoreText = _controller.score?.toString() ?? '';
    if (_score.text != scoreText) {
      _score.text = scoreText;
    }
    if (mounted) setState(() {});
  }

  void _onQueueChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _queue.state.removeListener(_onQueueChanged);
    _queue.dispose();
    _scrollController.dispose();
    _score.dispose();
    _scoreFocus.dispose();
    _notes.dispose();
    _notesFocus.dispose();
    final disposables = <Object>[
      ..._measurements.values,
      ..._measurementFocuses.values,
      for (final map in _fieldControllers.values) ...map.values,
      for (final map in _fieldFocusNodes.values) ...map.values,
    ];
    for (final d in disposables) {
      if (d is TextEditingController) {
        d.dispose();
      } else if (d is FocusNode) {
        d.dispose();
      }
    }
    super.dispose();
  }

  TextEditingController _controllerFor(IssueField field, String? index) =>
      issueFieldControllerFor(
        controllers: _fieldControllers,
        controller: _controller,
        field: field,
        index: index,
        isMounted: () => mounted,
        refresh: () => setState(() {}),
      );

  FocusNode _focusNodeFor(IssueField field, String? index) {
    return _fieldFocusNodes
        .putIfAbsent(field.fieldCode, () => {})
        .putIfAbsent(index, () => FocusNode());
  }

  Future<void> _runSave({required bool advance}) async {
    final outcome = await _controller.save();
    if (!mounted) return;
    switch (outcome) {
      case ItemSaveSuccess(offline: final offline):
        if (!offline) invalidateAfterAssessmentSave(ref, jobId);
        setState(() => _errorText = null);
        if (offline && advance) {
          showAppSnackBar(
            context,
            message: UiStrings.of(context)(
              TechnicianKeys.technicianItemOfflineSaved,
            ),
          );
        }
        if (advance) _advanceToNext();
      case ItemSaveValidationFailed():
        setState(() => _showValidation = true);
        focusFirstInvalidItemField(
          _controller,
          measurementFocuses: _measurementFocuses,
          scoreFocus: _scoreFocus,
          notesFocus: _notesFocus,
          fieldFocusFor: _focusNodeFor,
        );
      case ItemSaveFailure(alreadyBusy: true):
        break;
      case ItemSaveFailure():
        setState(
          () => _errorText = assessmentFailureMessage(
            UiStrings.of(context),
            Localizations.localeOf(context).languageCode,
            _controller,
          ),
        );
    }
  }

  void _saveManual() {
    setState(() => _showValidation = true);
    _runSave(advance: true);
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
      '/jobs/${Uri.encodeComponent(widget.jobId)}/items/${Uri.encodeComponent(next)}',
    );
  }

  void _skip() {
    _controller.skip();
    _advanceToNext();
  }

  bool get _showSavedNote =>
      _controller.lastSavedAt != null &&
      !_controller.autoSaveArmed &&
      !_controller.busy;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final language = Localizations.localeOf(context).languageCode;
    ref.listen<AsyncValue<bool>>(connectivityProvider, (previous, next) {
      if (next.value == true && previous?.value != true) {
        _actions.flushQueuedEvidence();
      }
    });
    final evidenceAsync = ref.watch(
      technicianEvidenceListProvider((jobId: jobId, itemCode: item.itemCode)),
    );
    final resultRecords = ref.watch(enumsProvider('result')).value;
    final evidenceTypes = ref.watch(enumsProvider('evidence-type')).value;
    final evidence = evidenceAsync.asData?.value ?? const <Evidence>[];
    final signature = evidence.map((e) => e.id).join(',');
    if (signature != _evidenceSignature) {
      _evidenceSignature = signature;
      _controller.setEvidence(evidence);
    }
    _controller.noteLanguage = language;
    final c = _controller;
    final readOnly = widget.readOnly;

    if (!readOnly &&
        !c.busy &&
        c.autoSaveArmed &&
        c.selectedResultCode != null &&
        c.canSave) {
      c.autoSaveArmed = false;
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
            c.evidence;
        c.setEvidence(fresh);
        _runSave(advance: false);
      });
    }

    final upload = _queue.state.value;
    final firstIssue = c.firstIssue;
    return ItemSheetFrame(
      eyebrow: widget.eyebrow,
      title: item.labelFor(language),
      safetyBadgeLabel: item.safetyCritical
          ? t(TechnicianKeys.technicianSafetyCritical)
          : null,
      progress: widget.progressValue,
      onClose: widget.onClose,
      scrollController: _scrollController,
      footer: ItemSaveBar(
        readOnly: readOnly,
        saving: c.busy && !readOnly,
        skipLabel: readOnly ? null : t(TechnicianKeys.technicianItemSkip),
        onSkip: readOnly ? null : _skip,
        primaryLabel: readOnly
            ? t(TechnicianKeys.technicianItemClose)
            : widget.nextItemCode == null
            ? t(TechnicianKeys.save)
            : t(TechnicianKeys.technicianItemSaveNext),
        onPrimary: readOnly ? widget.onClose : _saveManual,
        canSave: c.canSave,
        validationLine: readOnly || c.canSave || firstIssue == null
            ? null
            : validationIssueCopy(t, firstIssue, c),
      ),
      child: ItemSheetBody(
        controller: c,
        readOnly: readOnly,
        resultRecords: resultRecords,
        actions: _actions,
        upload: upload,
        evidenceTypes: evidenceTypes,
        onAnnotate: readOnly ? null : _actions.annotateEvidence,
        evidenceError: _evidenceError,
        showValidation: _showValidation,
        errorText: _errorText,
        savedNoteVisible: _showSavedNote,
        severityLabel: severityLabelFor(t, language, c),
        markedPhoto: _actions.markedPhoto,
        markCandidatePresent: _actions.markCandidate != null,
        onSelectResult: (code) {
          c.selectResult(code);
          setState(() {});
        },
        onUseSuggestion: () {
          c.useSuggestion();
          setState(() {});
        },
        onMark: _actions.markCandidate != null
            ? _actions.markCandidateDamage
            : () {
                final firstPhoto = c.evidence.firstWhere((e) => e.isPhoto);
                _actions.openEvidence(firstPhoto);
              },
        measurementControllerFor: (index) => _measurements[index]!,
        measurementFocusFor: (index) => _measurementFocuses[index],
        scoreController: _score,
        scoreFocusNode: _scoreFocus,
        fieldControllerFor: _controllerFor,
        fieldFocusFor: _focusNodeFor,
        onChanged: () => setState(() {}),
        notesController: _notes,
        notesFocusNode: _notesFocus,
      ),
    );
  }
}
