import 'package:design_system/design_system.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/item_sheet_frame.dart';
import 'package:technician_app/src/features/inspection/item_sheet_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const _bundle = <String, String>{
  'technicianSessionItemOf': 'Item {number} of {total}',
  'technicianSafetyCritical': 'Safety critical',
  'technicianItemMoreOptions': 'More options',
  'technicianItemSkip': 'Skip',
  'technicianItemSaveNext': 'Save & next',
  'save': 'Save',
  'note': 'Note',
  'technicianItemClose': 'Close',
  'technicianItemUseSuggestion': 'Use',
  'technicianItemSavedInline': 'Saved',
  'technicianItemOfflineSaved': 'Saved on this phone. It will sync.',
  'technicianItemScore': 'Score',
  'technicianItemNotesEnglish': 'Notes (English)',
  'technicianItemNotesArabic': 'Notes (Arabic)',
  'technicianItemEvidenceTitle': 'Photos & video',
  'technicianItemRequiredCount': '{count} required',
  'technicianIssueDetails': 'Issue details',
  'technicianEvidence': 'Evidence',
  'technicianPhoto': 'Photo',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
  'technicianNotes': 'Notes',
  'technicianNotesCount': '{done}/{required}',
  'technicianResult': 'Result',
  'technicianNotChecked': 'Not checked',
  'notChecked': 'Not checked',
  'technicianIssueFieldRequired': 'Select a result and required fields.',
  'technicianSessionEvidenceRequired': 'Add required evidence.',
  'technicianMeasurement': 'Measurement',
  'technicianMeasurementRequired': 'Measurement required',
  'technicianScoreHint': '{min}–{max}',
  'technicianScoreOutOfRange': 'Score must be {min}–{max}',
  'technicianSuggestedResult': 'Suggested',
  'technicianItemNotFoundTitle': 'Item not found',
  'technicianItemNotFound': 'This checklist item could not be found.',
  'technicianItemLoadFailed': 'Could not load item.',
  'error': 'Error',
  'retryAction': 'Retry',
  'cancel': 'Cancel',
};

const _results = <ReferenceRecord>[
  ReferenceRecord(
    code: 'NO_ISSUE_OBSERVED',
    labelKey: 'resultNoIssue',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'ATTENTION_RECOMMENDED',
    labelKey: 'resultAttention',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'DEFECT_FOUND',
    labelKey: 'resultDefect',
    selectable: true,
    order: 3,
  ),
  ReferenceRecord(
    code: 'NOT_APPLICABLE',
    labelKey: 'resultNa',
    selectable: true,
    order: 4,
  ),
];

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    setRemoteEnglish({
      ..._bundle,
      'resultNoIssue': 'No issue observed',
      'resultAttention': 'Attention recommended',
      'resultDefect': 'Defect found',
      'resultNa': 'Not applicable',
    });
  });

  testWidgets('TechnicianItemPage renders ItemSheetFrame with verdicts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final base = fixtures.checklist();
    final first = base.items.first;
    final checklist = Checklist(
      job: base.job,
      pinned: base.pinned,
      categories: base.categories,
      items: [
        ChecklistItem(
          itemCode: first.itemCode,
          itemVersionId: first.itemVersionId,
          categoryCode: first.categoryCode,
          sortOrder: first.sortOrder,
          labelEn: first.labelEn,
          labelAr: first.labelAr,
          instructionEn: first.instructionEn,
          instructionAr: first.instructionAr,
          standardSpecEn: first.standardSpecEn,
          standardSpecAr: first.standardSpecAr,
          measurementUnit: first.measurementUnit,
          sensorTool: first.sensorTool,
          safetyCritical: first.safetyCritical,
          multiPoint: first.multiPoint,
          multiPointIndexes: first.multiPointIndexes,
          allowFreeTextNote: first.allowFreeTextNote,
          noteRequirement: first.noteRequirement,
          evidenceRules: first.evidenceRules,
          resultOptions: const [
            'NO_ISSUE_OBSERVED',
            'ATTENTION_RECOMMENDED',
            'DEFECT_FOUND',
            'NOT_APPLICABLE',
          ],
          issueFields: first.issueFields,
          measurementBands: first.measurementBands,
          scoreBands: first.scoreBands,
          assessment: null,
        ),
      ],
      progress: base.progress,
      serverRevision: base.serverRevision,
    );
    final item = checklist.items.first;
    final store = OfflineStore(
      OfflineDatabase(NativeDatabase.memory()),
      strictScope: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          offlineStoreProvider.overrideWithValue(store),
          technicianChecklistProvider('job-1')
              .overrideWith((ref) async => checklist),
          technicianEvidenceListProvider((
            jobId: 'job-1',
            itemCode: item.itemCode,
          )).overrideWith((ref) async => const <Evidence>[]),
          enumsProvider('result').overrideWith((ref) async => _results),
          enumsProvider('evidence-type').overrideWith((ref) async => const []),
          connectivityProvider.overrideWith((ref) => Stream<bool>.value(true)),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: TechnicianItemPage(
            jobId: 'job-1',
            itemCode: item.itemCode,
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ItemSheetFrame), findsOneWidget);
    expect(find.text('No issue observed'), findsOneWidget);
    expect(find.text('Attention recommended'), findsOneWidget);
    expect(find.text('Defect found'), findsOneWidget);
    // Single-item checklist: last item primary reads "Save" (T4).
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
