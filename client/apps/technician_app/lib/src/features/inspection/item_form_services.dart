import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';
import 'item_payload.dart';
import 'measurement_rules.dart';

/// Host-side services for the item form (T4): persistence seams,
/// post-save invalidations, failure copy, and focus/field-controller
/// plumbing. Split from the pure logic file so the controller chain
/// stays widget-free.

/// Lazily creates (and seeds) the text controller for one issue field.
TextEditingController issueFieldControllerFor({
  required Map<String, Map<String?, TextEditingController>> controllers,
  required ItemAssessmentController controller,
  required IssueField field,
  required String? index,
  required bool Function() isMounted,
  required VoidCallback refresh,
}) {
  return controllers.putIfAbsent(field.fieldCode, () => {}).putIfAbsent(
    index,
    () {
      final ctrl = TextEditingController(
        text: controller.textValues[field.fieldCode]?[index] ?? '',
      );
      ctrl.addListener(() {
        controller.setTextValue(field.fieldCode, index, ctrl.text);
        if (isMounted()) refresh();
      });
      return ctrl;
    },
  );
}

/// Creates one measurement text controller (and focus node) per executable
/// measurement field and served point index, seeded from the stored values.
void seedMeasurementControllers({
  required ItemAssessmentController controller,
  required Map<String, Map<String?, TextEditingController>> controllers,
  required Map<String, Map<String?, FocusNode>> focuses,
  required void Function(String fieldCode, String? index) onChanged,
}) {
  for (final field in controller.item.executableMeasurementFields) {
    for (final index in controller.measurementIndexes) {
      final ctrl = TextEditingController();
      final value = controller.measurementsByField[field.fieldCode]?[index];
      if (value != null) {
        ctrl.text = formatItemNumber(value);
      }
      ctrl.addListener(() => onChanged(field.fieldCode, index));
      controllers.putIfAbsent(field.fieldCode, () => {})[index] = ctrl;
      focuses.putIfAbsent(field.fieldCode, () => {})[index] = FocusNode();
    }
  }
}

/// Disposes every text controller and focus node the item sheet owns.
void disposeItemSheetControls({
  required Map<String, Map<String?, TextEditingController>> measurements,
  required Map<String, Map<String?, FocusNode>> measurementFocuses,
  required Map<String, Map<String?, TextEditingController>> fieldControllers,
  required Map<String, Map<String?, FocusNode>> fieldFocusNodes,
}) {
  for (final map in measurements.values) {
    for (final controller in map.values) {
      controller.dispose();
    }
  }
  for (final map in measurementFocuses.values) {
    for (final focus in map.values) {
      focus.dispose();
    }
  }
  for (final map in fieldControllers.values) {
    for (final controller in map.values) {
      controller.dispose();
    }
  }
  for (final map in fieldFocusNodes.values) {
    for (final focus in map.values) {
      focus.dispose();
    }
  }
}

/// Online save seam (legacy path, unchanged).
Future<Assessment> saveAssessmentRemote(
  WidgetRef ref,
  String jobId,
  String itemCode,
  AssessmentRequest request,
  String idempotencyKey,
) => ref
    .read(technicianApiProvider)
    .saveAssessment(jobId, itemCode, request, idempotencyKey: idempotencyKey);

/// Offline queue seam (legacy local-assessment map, unchanged).
Future<void> queueAssessmentOffline(
  WidgetRef ref,
  String jobId,
  String itemCode,
  AssessmentRequest request,
) async {
  final store = ref.read(offlineStoreProvider);
  await store.saveCleanAssessmentLocally(
    jobId: jobId,
    itemCode: itemCode,
    request: request,
    assessment: {
      'itemCode': itemCode,
      'resultCode': request.resultCode,
      'score': request.score,
      'severityCode': request.severityCode,
      'notesEn': request.notesEn,
      'notesAr': request.notesAr,
      'reasonCode': request.reasonCode,
      'scoreOverrideReason': request.scoreOverrideReason,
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
    idempotencyKey: 'assessment-$itemCode-${request.clientRevision}',
  );
  ref.invalidate(syncQueueStatusProvider);
}

/// Post-save invalidations (legacy online-success set).
void invalidateAfterAssessmentSave(WidgetRef ref, String jobId) {
  ref
    ..invalidate(technicianChecklistProvider(jobId))
    ..invalidate(technicianSummaryProvider(jobId))
    ..invalidate(technicianJobSummaryProvider(jobId))
    ..invalidate(technicianJobPageProvider);
}

/// Localized failure message from controller field errors.
String assessmentFailureMessage(
  UiStrings t,
  String language,
  ItemAssessmentController controller,
) {
  final messages = controller.fieldErrors.values
      .map((error) => error.messageFor(language))
      .where((message) => message.isNotEmpty)
      .toList(growable: false);
  return messages.isEmpty
      ? t(TechnicianKeys.commonActionFailed)
      : messages.join('\n');
}

/// Applies one measurement text edit: parses at the field's precision,
/// records the inline error, stores the normalized reading and mirrors the
/// refreshed score into its text field.
void applyMeasurementInput({
  required ItemAssessmentController controller,
  required String fieldCode,
  required String? index,
  required String text,
  required TextEditingController scoreController,
}) {
  final field = controller.item.measurementField(fieldCode);
  final input = parseMeasurementInput(
    text,
    decimalPlaces: field?.decimalPlaces,
  );
  controller
    ..setMeasurementError(fieldCode, index, input.error)
    ..setMeasurement(index, input.value, fieldCode: fieldCode);
  final scoreText = controller.score?.toString() ?? '';
  if (scoreController.text != scoreText) {
    scoreController.text = scoreText;
  }
}

/// Focuses the first invalid field (legacy order: measurement →
/// score → number/text issue fields).
void focusFirstInvalidItemField(
  ItemAssessmentController controller, {
  required Map<String, Map<String?, FocusNode>> measurementFocuses,
  required FocusNode scoreFocus,
  required FocusNode scoreReasonFocus,
  required FocusNode notesFocus,
  required FocusNode Function(IssueField field, String? index) fieldFocusFor,
}) {
  if (!controller.measurementsComplete) {
    for (final field in controller.item.executableMeasurementFields) {
      for (final index in controller.measurementIndexes) {
        if (controller.measurementsByField[field.fieldCode]?[index] == null) {
          measurementFocuses[field.fieldCode]?[index]?.requestFocus();
          return;
        }
      }
    }
  }
  if (controller.scoreMissing || !controller.scoreValid) {
    scoreFocus.requestFocus();
    return;
  }
  if (controller.scoreOverrideReasonMissing) {
    scoreReasonFocus.requestFocus();
    return;
  }
  for (final field in controller.item.issueFields) {
    if (field.role == FieldRole.measurement ||
        (field.inputType == 'TEXT' && !field.allowFreeText)) {
      continue;
    }
    for (final index in controller.indexesFor(field)) {
      if (!controller.dependencySatisfied(field, index)) {
        continue;
      }
      if ((field.inputType == 'NUMBER' || field.inputType == 'TEXT') &&
          controller.isMissing(field, index)) {
        fieldFocusFor(field, index).requestFocus();
        return;
      }
    }
  }
  final first = controller.firstIssue;
  if (first != null &&
      (first.kind == ItemValidationKind.noteRequired ||
          first.kind == ItemValidationKind.noteTooShort)) {
    notesFocus.requestFocus();
  }
}

Future<List<String>> existingSha256For(
  WidgetRef ref,
  String jobId,
  String itemCode,
) async {
  final evidence =
      ref
          .read(
            technicianEvidenceListProvider((jobId: jobId, itemCode: itemCode)),
          )
          .value ??
      const <Evidence>[];
  final local = await ref
      .read(offlineStoreProvider)
      .evidenceForItem(jobId, itemCode);
  return <String>[
    ...evidence.map((value) => value.sha256).whereType<String>(),
    ...local
        .where((value) => value.state != 'RECEIVED')
        .map((value) => value.sha256),
  ];
}

Future<Uint8List?> evidenceBytesFor(WidgetRef ref, Evidence evidence) async {
  try {
    if (evidence.id.startsWith('local-')) {
      final local = await ref
          .read(offlineStoreProvider)
          .evidenceForItem(evidence.jobId, evidence.itemCode);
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
        .evidenceContent(evidence.jobId, evidence.itemCode, evidence.id);
    return Uint8List.fromList(bytes);
  } on Object {
    return null;
  }
}
