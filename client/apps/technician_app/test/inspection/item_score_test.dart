import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/inspection/item_score.dart';
import 'package:technician_app/src/inspection_models.dart';

import 'support/item_sheet_fixture.dart';

const _defectBand = ScoreBand(
  resultCode: 'DEFECT_FOUND',
  minScore: 0,
  maxScore: 60,
  defaultScore: 30,
  criteriaEn: 'Defect',
  criteriaAr: 'عيب',
);

ChecklistItem _item({ScoreBand? band}) {
  final base = itemSheetChecklist().items.firstWhere(
    (item) => item.labelEn == 'Brake lines and hoses',
  );
  return ChecklistItem.fromJson({
    ...base.toJson(),
    'scoreBands': [if (band != null) band.toJson()],
  });
}

void main() {
  group('defaultScoreForResult mirrors the server defaults', () {
    const expected = <String, int?>{
      'NO_ISSUE_OBSERVED': 100,
      'ATTENTION_RECOMMENDED': 70,
      'DEFECT_FOUND': 40,
      'NOT_APPLICABLE': null,
      'COULD_NOT_VERIFY': null,
      'NOT_CHECKED': null,
    };
    expected.forEach((result, score) {
      test('$result -> $score', () {
        expect(defaultScoreForResult(result), score);
      });
    });

    test('null and unknown results -> null', () {
      expect(defaultScoreForResult(null), isNull);
      expect(defaultScoreForResult('SOMETHING_NEW'), isNull);
    });
  });

  group('scoreBandForResult is the server lookup', () {
    test('exact result match only', () {
      final item = _item(band: _defectBand);
      final band = scoreBandForResult(item, 'DEFECT_FOUND');
      expect(band?.resultCode, 'DEFECT_FOUND');
      expect(band?.defaultScore, 30);
      expect(scoreBandForResult(item, 'NO_ISSUE_OBSERVED'), isNull);
      expect(scoreBandForResult(item, null), isNull);
    });
  });

  group('resolveAssessmentScore mirrors the server resolution order', () {
    void check(
      String name, {
      required String? result,
      required int? expected,
      ScoreBand? band,
      int? submitted,
      int? suggestion,
    }) {
      test(name, () {
        expect(
          resolveAssessmentScore(
            resultCode: result,
            scoreBand: band,
            submittedScore: submitted,
            measurementSuggestedScore: suggestion,
          ),
          expected,
        );
      });
    }

    // No score band: the approved per-result default applies to a null.
    check(
      'unbanded PASS null -> 100',
      result: 'NO_ISSUE_OBSERVED',
      expected: 100,
    );
    check(
      'unbanded ATTENTION null -> 70',
      result: 'ATTENTION_RECOMMENDED',
      expected: 70,
    );
    check('unbanded DEFECT null -> 40', result: 'DEFECT_FOUND', expected: 40);
    check(
      'unbanded explicit value is kept',
      result: 'DEFECT_FOUND',
      submitted: 55,
      expected: 55,
    );

    // Score band: null becomes the band default, an explicit value wins.
    check(
      'band default fills a null',
      result: 'DEFECT_FOUND',
      band: _defectBand,
      expected: 30,
    );
    check(
      'band keeps a manual override',
      result: 'DEFECT_FOUND',
      band: _defectBand,
      submitted: 45,
      expected: 45,
    );
    check(
      'out-of-band explicit value is returned unchanged (both sides reject)',
      result: 'DEFECT_FOUND',
      band: _defectBand,
      submitted: 90,
      expected: 90,
    );

    // Measurement suggestion: only when no band and no submitted score.
    check(
      'band wins over the measurement suggestion',
      result: 'DEFECT_FOUND',
      band: _defectBand,
      suggestion: 25,
      expected: 30,
    );
    check(
      'measurement suggestion fills a null without a band',
      result: 'DEFECT_FOUND',
      suggestion: 25,
      expected: 25,
    );
    check(
      'measurement suggestion is ignored when a score was submitted',
      result: 'DEFECT_FOUND',
      submitted: 45,
      suggestion: 25,
      expected: 45,
    );
    check(
      'per-result default is last in line',
      result: 'ATTENTION_RECOMMENDED',
      expected: 70,
    );

    // Non-inspection states: the server returns before any score logic.
    check(
      'N/A carries no score even with a submitted value',
      result: 'NOT_APPLICABLE',
      submitted: 40,
      expected: null,
    );
    check(
      'unable-to-inspect carries no score',
      result: 'COULD_NOT_VERIFY',
      submitted: 40,
      expected: null,
    );
    check('skipped carries no score', result: 'NOT_CHECKED', expected: null);
  });
}
