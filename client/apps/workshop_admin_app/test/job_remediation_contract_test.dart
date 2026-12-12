import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

void main() {
  test('reference status uses the selected language bundle', () {
    const records = [
      ReferenceRecord(code: 'ASSIGNED', labelKey: 'statusAssigned'),
    ];
    final arabic = UiStrings.fromMessages({'statusAssigned': 'تم التعيين'});
    expect(
      referenceStatusText(records, 'ASSIGNED', strings: arabic),
      'تم التعيين',
    );
  });
  test(
    'review contract preserves integer counts and verified asset records',
    () {
      final finding = ReviewFinding.fromJson({
        'itemVersionId': 'item',
        'stableCode': 'BRAKES',
        'evidencePhotos': 1,
        'evidenceVideos': 1,
        'issueValuesJson':
            '[{"fieldCode":"DEPTH","numericValue":4.5,"unitCode":"MM"}]',
        'evidence': [
          {'id': 'photo-id', 'type': 'PHOTO', 'status': 'VERIFIED'},
          {'id': 'video-id', 'type': 'VIDEO', 'status': 'VERIFIED'},
        ],
      });
      expect(finding.evidencePhotos.single['id'], 'photo-id');
      expect(finding.evidenceVideos.single['id'], 'video-id');
      expect(finding.issueValues['DEPTH'], '4.5 MM');
    },
  );
  test('job contract includes signature and assignment closing reason', () {
    expect(
      CleanJob.fromJson({'signaturePresent': true}).signaturePresent,
      isTrue,
    );
    final assignment = JobAssignment.fromJson({
      'reason': 'Initial',
      'endReason': 'Reassigned',
    });
    expect(assignment.reason, 'Initial');
    expect(assignment.endReason, 'Reassigned');
  });
}
