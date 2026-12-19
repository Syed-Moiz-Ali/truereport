import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/master_library/measurement_band_rules.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';

MeasurementBand band({
  String field = 'MEASUREMENT',
  String unit = 'bar',
  String direction = 'HIGHER_IS_BETTER',
  double min = 0,
  double max = 1,
  int sort = 0,
}) => MeasurementBand(
  fieldCode: field,
  unitCode: unit,
  direction: direction,
  minValue: min,
  maxValue: max,
  resultCode: 'PASS',
  sortOrder: sort,
);

IssueField numberField({
  required String code,
  int decimals = 0,
  String unitSet = 'UNIT',
}) => IssueField(
  fieldCode: code,
  inputType: 'NUMBER',
  optionSetCode: '',
  unitSetCode: unitSet,
  required: false,
  requiredForStatuses: const <String>[],
  minValue: null,
  maxValue: null,
  decimalPlaces: decimals,
  dependsOnFieldCode: '',
  dependsOnValueCode: '',
  allowMultiple: false,
  allowFreeText: false,
  sortOrder: 0,
  allowedValues: const <String>[],
);

MeasurementBandReport analyze(
  List<MeasurementBand> bands, {
  List<IssueField> fields = const <IssueField>[],
  Set<String> units = const <String>{'bar', 'mm'},
  bool unitsLoaded = true,
}) => analyzeMeasurementBands(
  bands: bands,
  issueFields: fields,
  servedUnits: units,
  unitsLoaded: unitsLoaded,
);

List<MeasurementBandIssueKind> kinds(MeasurementBandReport report) =>
    report.issues.map((i) => i.kind).toList(growable: false);

void main() {
  group('range diagnostics', () {
    test('contiguous bands are clean', () {
      final report = analyze([band(min: 0, max: 2), band(min: 2, max: 4)]);
      expect(report.hasIssues, isFalse);
    });

    test('overlap between bands is an error', () {
      final report = analyze([band(min: 0, max: 3), band(min: 2, max: 4)]);
      expect(kinds(report), [MeasurementBandIssueKind.overlap]);
      expect(report.hasErrors, isTrue);
    });

    test('gap between bands is a warning only', () {
      final report = analyze([band(min: 0, max: 2), band(min: 3, max: 4)]);
      expect(kinds(report), [MeasurementBandIssueKind.gap]);
      expect(report.hasErrors, isFalse);
      expect(report.warnings.single.lower, 2);
      expect(report.warnings.single.upper, 3);
    });

    test('reversed and zero-width ranges are errors', () {
      final reversed = analyze([band(min: 5, max: 2)]);
      expect(kinds(reversed), [MeasurementBandIssueKind.reversedRange]);
      final zero = analyze([band(min: 3, max: 3)]);
      expect(kinds(zero), [MeasurementBandIssueKind.zeroWidthRange]);
    });

    test('bands in different units or directions never overlap-check', () {
      final differentUnits = analyze([
        band(min: 0, max: 3, unit: 'bar'),
        band(min: 2, max: 4, unit: 'mm'),
      ]);
      expect(differentUnits.hasIssues, isFalse);
      final differentDirections = analyze([
        band(min: 0, max: 3, direction: 'HIGHER_IS_BETTER'),
        band(min: 2, max: 4, direction: 'LOWER_IS_BETTER'),
      ]);
      expect(differentDirections.hasIssues, isFalse);
    });
  });

  group('precision', () {
    test('bounds above a field decimalPlaces are an error', () {
      final report = analyze(
        [band(field: 'PAD', min: 2.55, max: 4.5)],
        fields: [numberField(code: 'PAD', decimals: 1)],
      );
      expect(kinds(report), [MeasurementBandIssueKind.precision]);
      expect(report.errors.single.allowedDecimals, 1);
      expect(report.errors.single.actualDecimals, 2);
    });

    test('a bound exactly at the field decimalPlaces is allowed', () {
      final report = analyze(
        [band(field: 'PAD', min: 2.5, max: 4.5)],
        fields: [numberField(code: 'PAD', decimals: 1)],
      );
      expect(report.hasIssues, isFalse);
    });

    test('the DB scale caps the allowed decimals', () {
      final report = analyze(
        [band(field: 'PAD', min: 2.5555, max: 4.5)],
        fields: [numberField(code: 'PAD', decimals: 5)],
      );
      expect(report.errors.single.allowedDecimals, measurementBandDbScale);
    });

    test('unconfigured precision only enforces the DB scale', () {
      expect(analyze([band(min: 1.234, max: 2.5)]).hasIssues, isFalse);
      expect(kinds(analyze([band(min: 1.2345, max: 2.5)])), [
        MeasurementBandIssueKind.precision,
      ]);
    });
  });

  group('units and fields', () {
    test('missing unit is an error, legacy unit is a warning', () {
      expect(kinds(analyze([band(unit: '')])), [
        MeasurementBandIssueKind.missingUnit,
      ]);
      final legacy = analyze([band(unit: 'psi_legacy')]);
      expect(kinds(legacy), [MeasurementBandIssueKind.unknownUnit]);
      expect(legacy.hasErrors, isFalse);
    });

    test('unknown units are not judged before the catalog loads', () {
      final report = analyze(
        [band(unit: 'psi_legacy')],
        units: const <String>{},
        unitsLoaded: false,
      );
      expect(report.hasIssues, isFalse);
    });

    test('a numeric field without a band is a warning', () {
      final report = analyze(
        [band(field: 'MEASUREMENT', min: 0, max: 2)],
        fields: [numberField(code: 'PAD')],
      );
      expect(kinds(report), [MeasurementBandIssueKind.fieldWithoutBand]);
      expect(report.warnings.single.fieldCode, 'PAD');
    });

    test('numeric field without a unit set is not banded', () {
      final report = analyze(
        const <MeasurementBand>[],
        fields: [numberField(code: 'ODOMETER', unitSet: '')],
      );
      expect(report.hasIssues, isFalse);
    });
  });

  group('report helpers', () {
    test('issues are grouped per band and per list', () {
      final report = analyze(
        [
          band(min: 0, max: 3),
          band(min: 2, max: 4),
          band(field: 'PAD', min: 2.55, max: 3),
        ],
        fields: [numberField(code: 'PAD', decimals: 1)],
      );
      expect(report.forBand(0), isEmpty);
      expect(report.forBand(1).single.kind, MeasurementBandIssueKind.overlap);
      expect(report.forBand(2).single.kind, MeasurementBandIssueKind.precision);
      expect(report.listLevel, isEmpty);
      expect(report.errors.length, 2);
    });
  });
}
