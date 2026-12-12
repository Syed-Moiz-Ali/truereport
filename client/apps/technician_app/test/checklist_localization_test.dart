import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';

void main() {
  group('Technician checklist dynamic localization', () {
    test('uses server-resolved label/instruction/standardSpec for 3rd languages and falls back cleanly for ar/en', () {
      final item = ChecklistItem.fromJson(const <String, dynamic>{
        'itemCode': 'BRK-PAD-01',
        'itemVersionId': 'iv-1',
        'categoryCode': 'BRAKES',
        'sortOrder': 0,
        'labelEn': 'Brake Pads',
        'labelAr': '',
        'instructionEn': 'Check pad thickness',
        'instructionAr': null,
        'standardSpecEn': '>= 3mm',
        'standardSpecAr': null,
        'safetyCritical': true,
        'multiPoint': false,
        'multiPointIndexes': <String>[],
        'allowFreeTextNote': false,
        'resultOptions': <String>['NO_ISSUE_OBSERVED', 'DEFECT_FOUND'],
        'scoreBands': <dynamic>[],
        'evidenceRules': <dynamic>[],
        'issueFields': <dynamic>[],
        'measurementBands': <dynamic>[],
        'label': 'Pastillas de freno',
        'instruction': 'Revisar grosor',
        'standardSpec': '>= 3mm (ES)',
      });

      expect(item.labelFor('es'), 'Pastillas de freno');
      expect(item.instructionFor('es'), 'Revisar grosor');
      expect(item.standardSpecFor('es'), '>= 3mm (ES)');

      // Arabic with empty labelAr falls back cleanly to resolved label or English instead of blank string.
      expect(item.labelFor('en'), 'Brake Pads');
      expect(item.labelFor('ar'), isNotEmpty);

      final bilingual = ChecklistItem.fromJson(const <String, dynamic>{
        'itemCode': 'BRK-PAD-02',
        'itemVersionId': 'iv-2',
        'categoryCode': 'BRAKES',
        'sortOrder': 1,
        'labelEn': 'Brake Discs',
        'labelAr': 'أقراص الفرامل',
        'instructionEn': 'Inspect scoring',
        'instructionAr': 'فحص التآكل',
        'safetyCritical': false,
        'multiPoint': false,
        'multiPointIndexes': <String>[],
        'allowFreeTextNote': false,
        'resultOptions': <String>['NO_ISSUE_OBSERVED'],
        'scoreBands': <dynamic>[],
        'evidenceRules': <dynamic>[],
        'issueFields': <dynamic>[],
        'measurementBands': <dynamic>[],
      });
      expect(bilingual.labelFor('ar'), 'أقراص الفرامل');
      expect(bilingual.instructionFor('ar'), 'فحص التآكل');
      expect(bilingual.labelFor('en'), 'Brake Discs');

      final option = IssueOption.fromJson(const <String, dynamic>{
        'code': 'SEVERE',
        'labelEn': 'Severe',
        'labelAr': '',
        'sortOrder': 0,
        'label': 'Severo',
      });
      expect(option.labelFor('es'), 'Severo');
      expect(option.labelFor('ar'), isNotEmpty);
    });
  });
}
