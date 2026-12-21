/// T-07: dynamic measurement execution - field-scoped bands, served point
/// lists and per-field precision. Pure rules + controller + one widget mount.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/features/inspection/item_assessment_logic.dart';
import 'package:technician_app/src/features/inspection/item_measurement_section.dart';
import 'package:technician_app/src/features/inspection/item_payload.dart';
import 'package:technician_app/src/features/inspection/measurement_rules.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/item_sheet_fixture.dart';

ChecklistItem _baseItem() => itemSheetChecklist().items.firstWhere(
  (item) => item.labelEn == 'Brake lines and hoses',
);

Map<String, dynamic> _field(
  String code, {
  String? label,
  int? decimals,
  String? unitSet = 'UNIT',
}) => {
  'fieldCode': code,
  'fieldRole': 'MEASUREMENT',
  'labelEn': label ?? code,
  'labelAr': label ?? code,
  'inputType': 'NUMBER',
  'unitSetCode': unitSet,
  'decimalPlaces': decimals,
};

Map<String, dynamic> _band(
  String field,
  String unit,
  String direction,
  num min,
  num max,
  String result,
  int score,
  String label,
) => {
  'fieldCode': field,
  'unitCode': unit,
  'direction': direction,
  'minValue': min,
  'maxValue': max,
  'resultCode': result,
  'defaultScore': score,
  'labelEn': label,
  'labelAr': label,
};

ChecklistItem _item({
  List<Map<String, dynamic>>? fields,
  List<Map<String, dynamic>>? bands,
  String? unit = 'mm',
  bool multiPoint = false,
  List<String> indexes = const [],
  Assessment? assessment,
}) {
  final base = _baseItem();
  return ChecklistItem.fromJson({
    ...base.toJson(),
    'measurementUnit': unit,
    'measurementBands': bands ?? const [],
    'issueFields': fields ?? const [],
    'multiPoint': multiPoint,
    'multiPointIndexes': indexes,
    'assessment': assessment?.toJson(),
  });
}

ItemAssessmentController _controller(ChecklistItem item) =>
    seedItemAssessmentController(item: item, readOnly: false);

List<Map<String, dynamic>> get _padAndFluidFields => [
  _field('PAD_MM', label: 'Pad thickness', decimals: 2),
  _field('FLUID_MM', label: 'Fluid level', decimals: 1),
];

List<Map<String, dynamic>> get _padAndFluidBands => [
  _band(
    'PAD_MM',
    'mm',
    'LOWER_IS_WORSE',
    0,
    5,
    'DEFECT_FOUND',
    30,
    'Below minimum',
  ),
  _band(
    'PAD_MM',
    'mm',
    'LOWER_IS_WORSE',
    5.001,
    99,
    'NO_ISSUE_OBSERVED',
    100,
    'Within spec',
  ),
  _band(
    'FLUID_MM',
    'mm',
    'HIGHER_IS_BETTER',
    0,
    2,
    'NO_ISSUE_OBSERVED',
    100,
    'Within spec',
  ),
  _band(
    'FLUID_MM',
    'mm',
    'HIGHER_IS_BETTER',
    2.001,
    99,
    'DEFECT_FOUND',
    30,
    'Below minimum',
  ),
];

void main() {
  group('field-scoped bands', () {
    test('two measurement fields never share a band list', () {
      final item = _item(fields: _padAndFluidFields, bands: _padAndFluidBands);
      expect(
        item.bandForValue(1, fieldCode: 'PAD_MM')?.resultCode,
        'DEFECT_FOUND',
      );
      expect(
        item.bandForValue(1, fieldCode: 'FLUID_MM')?.resultCode,
        'NO_ISSUE_OBSERVED',
      );
      // Unscoped lookup keeps the legacy global behaviour (served order).
      expect(item.bandForValue(1)?.fieldCode, 'PAD_MM');
    });

    test('every measurement field is executable with its own unit', () {
      final item = _item(fields: _padAndFluidFields, bands: _padAndFluidBands);
      final fields = item.executableMeasurementFields;
      expect(fields.map((field) => field.fieldCode), ['PAD_MM', 'FLUID_MM']);
      expect(fields.map((field) => field.unitCode), ['mm', 'mm']);
      expect(fields.map((field) => field.decimalPlaces), [2, 1]);
    });

    test('suggestion takes the worst band across fields', () {
      final c = _controller(
        _item(fields: _padAndFluidFields, bands: _padAndFluidBands),
      )..selectResult('NO_ISSUE_OBSERVED');
      c.setMeasurement(null, 4, fieldCode: 'PAD_MM');
      expect(c.suggestedResultCode, 'DEFECT_FOUND');
      c.setMeasurement(null, 6, fieldCode: 'PAD_MM');
      expect(c.suggestedResultCode, 'NO_ISSUE_OBSERVED');
      c.setMeasurement(null, 4, fieldCode: 'FLUID_MM');
      expect(c.suggestedResultCode, 'DEFECT_FOUND');
    });
  });

  group('band preview parity with the server', () {
    // Server `TechnicianInspectionService.bandFor`: served order, field
    // identity, inclusive min/max - the unit and direction are NOT part of
    // the match (they only group authoring validation in ConfigValidators).
    MeasurementBand? serverBandFor(
      List<MeasurementBand> bands,
      String fieldCode,
      double value,
    ) {
      for (final band in bands) {
        if (band.fieldCode != fieldCode) {
          continue;
        }
        if (value < band.minValue! || value > band.maxValue!) {
          continue;
        }
        return band;
      }
      return null;
    }

    test('client match equals the server match over a value grid', () {
      final item = _item(
        fields: _padAndFluidFields,
        bands: [
          // Overlapping across directions/units is legal: the grouping is
          // per field+unit+direction, so served order decides the match.
          ..._padAndFluidBands,
          _band(
            'PAD_MM',
            'mm',
            'HIGHER_IS_BETTER',
            3,
            8,
            'ATTENTION_RECOMMENDED',
            70,
            'Worn',
          ),
        ],
      );
      for (final field in item.executableMeasurementFields) {
        for (var value = 0.0; value <= 100; value += 0.5) {
          expect(
            item.bandForValue(value, fieldCode: field.fieldCode)?.resultCode,
            serverBandFor(
              item.measurementBands,
              field.fieldCode,
              value,
            )?.resultCode,
            reason: 'field ${field.fieldCode} value $value',
          );
        }
      }
    });
  });

  group('served point lists', () {
    test('renders any point list the server serves', () {
      final item = _item(
        fields: [_field('PAD_MM')],
        bands: _padAndFluidBands,
        multiPoint: true,
        indexes: const ['INNER', 'MIDDLE', 'OUTER', 'UPPER', 'LOWER', 'EXTRA'],
      );
      final c = _controller(item);
      expect(c.measurementIndexes, hasLength(6));
      expect(c.measurementIndexes.first, 'INNER');
      expect(c.measurementIndexes.last, 'EXTRA');
    });

    test('classic four corners and non-point items', () {
      final corners = _controller(
        _item(
          fields: [_field('PAD_MM')],
          multiPoint: true,
          indexes: const ['FL', 'FR', 'RL', 'RR'],
        ),
      );
      expect(corners.measurementIndexes, ['FL', 'FR', 'RL', 'RR']);
      final single = _controller(
        _item(fields: [_field('PAD_MM')], indexes: const ['FL']),
      );
      expect(single.measurementIndexes, [null]);
    });

    test('empty served list on a multi-point item degrades to one slot', () {
      final c = _controller(
        _item(fields: [_field('PAD_MM')], multiPoint: true),
      );
      expect(c.measurementIndexes, [null]);
    });

    test('payload keeps one row per field and point', () {
      final c = _controller(
        _item(
          fields: _padAndFluidFields,
          bands: _padAndFluidBands,
          multiPoint: true,
          indexes: const ['FL', 'RR'],
        ),
      )..selectResult('NO_ISSUE_OBSERVED');
      c
        ..setMeasurement('FL', 2, fieldCode: 'PAD_MM')
        ..setMeasurement('RR', 4, fieldCode: 'PAD_MM')
        ..setMeasurement('FL', 1, fieldCode: 'FLUID_MM');
      final measurements = c.buildRequest().measurements;
      expect(measurements, hasLength(3));
      expect(
        measurements.map(
          (m) => '${m.fieldCode}|${m.valueIndex}|${m.numericValue}',
        ),
        ['PAD_MM|FL|2.0', 'PAD_MM|RR|4.0', 'FLUID_MM|FL|1.0'],
      );
      expect(measurements.first.unitCode, 'mm');
    });
  });

  group('precision', () {
    test('parses separators, rounds to the field and rejects beyond scale', () {
      expect(parseMeasurementInput('2,5').value, 2.5);
      expect(parseMeasurementInput('-3,25', decimalPlaces: 2).value, -3.25);
      expect(parseMeasurementInput('2.456', decimalPlaces: 2).value, 2.46);
      expect(
        parseMeasurementInput('2.4567', decimalPlaces: 2).error,
        MeasurementInputError.tooManyDecimals,
      );
      expect(parseMeasurementInput('abc').error, MeasurementInputError.invalid);
      expect(parseMeasurementInput('  ').value, isNull);
      expect(parseMeasurementInput('  ').error, MeasurementInputError.none);
      // A configured precision above the storage scale is capped at 3.
      expect(allowedMeasurementDecimals(5), measurementStorageScale);
      expect(
        parseMeasurementInput('1.2345', decimalPlaces: 5).error,
        MeasurementInputError.tooManyDecimals,
      );
    });

    test('controller stores readings at the configured precision', () {
      final c = _controller(
        _item(fields: _padAndFluidFields, bands: _padAndFluidBands),
      );
      c.setMeasurement(null, 2.456, fieldCode: 'PAD_MM');
      c.setMeasurement(null, 2.456, fieldCode: 'FLUID_MM');
      expect(c.measurementsByField['PAD_MM']![null], 2.46);
      expect(c.measurementsByField['FLUID_MM']![null], 2.5);
    });

    test('band ranges format at the field precision without hiding digits', () {
      expect(formatMeasurementBound(3, 2), '3.00');
      expect(formatMeasurementBound(5.5, 2), '5.50');
      expect(formatMeasurementBound(5.499, 2), '5.499');
      expect(formatMeasurementBound(3, null), '3');
      final band = MeasurementBand.fromJson(
        _band(
          'PAD_MM',
          'mm',
          'LOWER_IS_WORSE',
          3,
          5.499,
          'ATTENTION_RECOMMENDED',
          70,
          'Worn',
        ),
      );
      expect(formatBandRange(band, 2), '3.00 – 5.499 mm');
      expect(formatBandRange(band, null), '3 – 5.499 mm');
    });

    test('input errors block completion without crashing the matrix', () {
      final c = _controller(
        _item(
          fields: [_field('PAD_MM', decimals: 2)],
          bands: _padAndFluidBands,
        ),
      )..selectResult('NO_ISSUE_OBSERVED');
      c.setMeasurement(null, 2, fieldCode: 'PAD_MM');
      expect(c.measurementsComplete, isTrue);
      c.setMeasurementError(
        'PAD_MM',
        null,
        MeasurementInputError.tooManyDecimals,
      );
      expect(c.measurementsComplete, isFalse);
      expect(c.firstMissingMeasurementIndex, isNull);
      expect(
        c.validationIssues.map((issue) => issue.kind),
        contains(ItemValidationKind.measurementRequired),
      );
      c.setMeasurementError('PAD_MM', null, MeasurementInputError.none);
      expect(c.measurementsComplete, isTrue);
      expect(c.measurementErrors, isEmpty);
    });
  });

  group('seeding', () {
    Assessment saved(List<Measurement> measurements) => Assessment(
      id: 'a-1',
      itemCode: _baseItem().itemCode,
      itemVersionId: _baseItem().itemVersionId,
      resultCode: 'DEFECT_FOUND',
      severityCode: null,
      score: 30,
      suggestedResultCode: null,
      suggestedScore: null,
      bandResultCode: null,
      state: 'SYNCED',
      clientRevision: 1,
      serverRevision: 1,
      notesEn: null,
      notesAr: null,
      reasonCode: null,
      version: 1,
      issueValues: const [],
      measurements: measurements,
      evidence: const [],
    );

    test('saved rows restore per field and point', () {
      final c = _controller(
        _item(
          fields: _padAndFluidFields,
          bands: _padAndFluidBands,
          multiPoint: true,
          indexes: const ['FL', 'RR'],
          assessment: saved(const [
            Measurement(
              fieldCode: 'PAD_MM',
              valueIndex: 'FL',
              numericValue: 2.5,
              unitCode: 'mm',
            ),
            Measurement(
              fieldCode: 'FLUID_MM',
              valueIndex: 'RR',
              numericValue: 1,
              unitCode: 'mm',
            ),
          ]),
        ),
      );
      expect(c.measurementsByField['PAD_MM']!['FL'], 2.5);
      expect(c.measurementsByField['FLUID_MM']!['RR'], 1);
    });

    test('legacy MEASUREMENT rows keep working on a single field', () {
      final c = _controller(
        _item(
          fields: [_field('PAD_MM')],
          bands: _padAndFluidBands,
          assessment: saved(const [
            Measurement(
              fieldCode: 'MEASUREMENT',
              valueIndex: null,
              numericValue: 4,
              unitCode: 'mm',
            ),
          ]),
        ),
      );
      expect(c.measurementsByField['PAD_MM']![null], 4);
    });
  });

  group('legacy items', () {
    test('bands without a measurement field keep the synthetic field', () {
      final c = _controller(
        _item(
          bands: [
            _band(
              'MEASUREMENT',
              'mm',
              'LOWER_IS_WORSE',
              0,
              3,
              'DEFECT_FOUND',
              30,
              'Low',
            ),
          ],
        ),
      )..selectResult('DEFECT_FOUND');
      expect(
        c.item.executableMeasurementFields.single.fieldCode,
        'MEASUREMENT',
      );
      expect(c.measurementIndexes, [null]);
      c.setMeasurement(null, 2);
      final measurement = c.buildRequest().measurements.single;
      expect(measurement.fieldCode, 'MEASUREMENT');
      expect(measurement.numericValue, 2);
      expect(measurement.unitCode, 'mm');
      expect(c.measurementsComplete, isTrue);
    });

    test('an item with no measurement config stays inert', () {
      final c = _controller(_item(unit: null));
      expect(c.item.executableMeasurementFields, isEmpty);
      expect(c.measurementRequired, isFalse);
      expect(c.measurementsComplete, isTrue);
    });
  });

  group('measurement section', () {
    Widget mount(ItemAssessmentController controller) {
      final controllers = <String, Map<String?, TextEditingController>>{};
      return MaterialApp(
        theme: buildTorqueTheme(AppTheme.light),
        home: UiStringsScope(
          strings: UiStrings.fromMessages(const {
            'technicianMeasurement': 'Measurement',
            'technicianEnterReading': 'Enter reading',
            'decimalPlaces': 'Decimal places',
          }),
          child: Scaffold(
            body: SingleChildScrollView(
              child: ItemMeasurementSection(
                controller: controller,
                language: 'en',
                showValidation: false,
                enabled: true,
                measurementControllerFor: (field, index) => controllers
                    .putIfAbsent(field.fieldCode, () => {})
                    .putIfAbsent(index, TextEditingController.new),
                measurementFocusFor: (field, index) => null,
                scoreController: TextEditingController(),
                scoreFocusNode: FocusNode(),
                scoreReasonController: TextEditingController(),
                scoreReasonFocusNode: FocusNode(),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('one input per field and served point, bands stay scoped', (
      tester,
    ) async {
      final c = _controller(
        _item(
          fields: _padAndFluidFields,
          bands: _padAndFluidBands,
          multiPoint: true,
          indexes: const ['FL', 'FR'],
        ),
      );
      c
        ..setMeasurement('FL', 1, fieldCode: 'PAD_MM')
        ..setMeasurement('FR', 1, fieldCode: 'PAD_MM')
        ..setMeasurement('FL', 1, fieldCode: 'FLUID_MM')
        ..setMeasurement('FR', 1, fieldCode: 'FLUID_MM');
      await tester.pumpWidget(mount(c));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('item-measurement-PAD_MM-FL')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('item-measurement-FLUID_MM-RR')),
        findsNothing,
      );
      expect(find.byType(TorqueField), findsNWidgets(4));
      // PAD 1 mm = defect, FLUID 1 mm = within spec: no cross-field bleed.
      expect(find.text('Below minimum'), findsNWidgets(2));
      expect(find.text('Within spec'), findsNWidgets(2));
      expect(find.text('0.00 – 5.00 mm'), findsNWidgets(2));
    });
  });
}
