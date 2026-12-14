import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';

/// FULLTEST S4 (technician): inspection_models.dart defensive parsing —
/// scalar coercion branches (num/string/bool variants), every model's
/// fromJson/toJson, localization label resolution chains, band contains,
/// sync/conflict shapes, and ApiFieldError extraction paths.
void main() {
  group('scalar coercion through JobSummary', () {
    test('numeric strings, decimals and garbage coerce safely', () {
      final job = JobSummary.fromJson({
        'id': 42,
        'reference': 'R1',
        'status': 'ASSIGNED',
        'templateVersionNo': '3',
        'vehicleYear': '2022.9',
        'odometerValue': 'garbage',
        'completedItems': 2.7,
        'totalItems': '10',
        'version': true,
      });
      expect(job.id, '42');
      expect(job.templateVersionNo, 3);
      expect(job.vehicleYear, 2022);
      expect(job.odometerValue, isNull);
      expect(job.completedItems, 2);
      expect(job.totalItems, 10);
      expect(job.version, 0, reason: 'bool is not numeric');
      expect(job.assignmentStatus, 'ACCEPTED');
      expect(job.templateNameFor('ar'), '');
      expect(job.toJson()['id'], '42');
    });

    test('page round trip', () {
      final page = JobSummaryPage.fromJson({
        'items': [
          {'id': 'j1', 'reference': 'R'},
        ],
        'page': 1,
        'size': 20,
        'total': 8,
        'totalPages': 1,
      });
      expect(page.items.single.id, 'j1');
      expect(page.toJson()['totalPages'], 1);
      expect(JobSummaryPage.fromJson({}).items, isEmpty);
    });

    test('bool coercion variants via checklist item flags', () {
      ChecklistItem itemWith(Map<String, dynamic> extra) =>
          ChecklistItem.fromJson({'itemCode': 'X', ...extra});
      expect(itemWith({'safetyCritical': 'yes'}).safetyCritical, isTrue);
      expect(itemWith({'safetyCritical': 1}).safetyCritical, isTrue);
      expect(itemWith({'safetyCritical': 'no'}).safetyCritical, isFalse);
      expect(itemWith({'safetyCritical': 'TRUE'}).safetyCritical, isTrue);
      expect(
        itemWith({'safetyCritical': 'garbage', 'multiPoint': 0}).multiPoint,
        isFalse,
      );
      expect(itemWith({}).safetyCritical, isFalse);
    });
  });

  group('catalogue models', () {
    test('pinned template and category label resolution', () {
      final pinned = PinnedTemplate.fromJson({
        'templateVersionId': 'tv1',
        'templateVersionNo': '2',
        'snapshotHash': '',
      });
      expect(pinned.templateVersionNo, 2);
      expect(pinned.snapshotHash, isNull, reason: 'empty string becomes null');
      expect(pinned.toJson()['templateVersionId'], 'tv1');

      const category = Category(
        code: 'BRK',
        nameEn: 'Brakes',
        nameAr: 'فرامل',
        iconCode: null,
        sortOrder: 1,
      );
      expect(category.nameFor('ar'), 'فرامل');
      expect(category.nameFor('es'), 'Brakes');
      const blankEn = Category(
        code: 'MISC',
        nameEn: ' ',
        nameAr: 'عام',
        iconCode: 'i',
        sortOrder: 0,
      );
      expect(blankEn.nameFor('en'), 'عام', reason: 'blank en falls back to ar');
      expect(category.toJson()['iconCode'], isNull);
    });

    test('score band and evidence rule round trips', () {
      final band = ScoreBand.fromJson({
        'resultCode': 'DEFECT_FOUND',
        'minScore': 0,
        'maxScore': 49,
        'defaultScore': 20,
        'criteriaEn': 'bad',
        'criteriaAr': 'سيئ',
      });
      expect(band.defaultScore, 20);
      expect(band.toJson()['resultCode'], 'DEFECT_FOUND');

      final rule = EvidenceRule.fromJson({
        'resultCode': 'DEFECT_FOUND',
        'minPhotos': 2,
        'minVideos': 1,
        'requiredEvidenceType': 'PHOTO',
      });
      expect(rule.minPhotos, 2);
      expect(rule.minNotesChars, 0);
      expect(rule.toJson()['requiredEvidenceType'], 'PHOTO');
    });

    test('issue option label resolution chains', () {
      IssueOption option({
        String? label,
        String en = 'Worn',
        String ar = 'بالٍ',
      }) => IssueOption.fromJson({
        'code': 'WORN',
        'labelEn': en,
        'labelAr': ar,
        'labelKey': 'option.issueType.worn',
        'label': label,
      });
      expect(option(label: 'Desgastado').labelFor('es'), 'Desgastado');
      expect(option(label: 'Desgastado').labelFor('ar'), 'بالٍ');
      expect(
        option(label: 'Desgastado', ar: ' ').labelFor('ar'),
        'Desgastado',
        reason: 'ar falls back to localized label',
      );
      expect(option().labelFor('en'), 'Worn');
      expect(option(en: ' ', ar: 'بالٍ').labelFor('en'), 'بالٍ');
      expect(
        option().labelFor('fr'),
        'Worn',
        reason: 'no localized label -> en',
      );
      expect(
        option().toJson().containsKey('label'),
        isFalse,
        reason: 'null label omitted from toJson',
      );
      expect(option(label: 'X').toJson()['label'], 'X');
    });

    test('issue field label and allowed-option logic', () {
      final field = IssueField.fromJson({
        'fieldCode': 'SEVERITY',
        'labelEn': 'Severity',
        'labelAr': 'الخطورة',
        'inputType': 'SELECT',
        'optionSetCode': 'SEVERITY',
        'options': [
          {'code': 'MINOR', 'labelEn': 'Minor'},
          {'code': 'MAJOR', 'labelEn': 'Major'},
        ],
        'allowedOptionCodes': ['MINOR'],
        'required': true,
        'minValue': '1.5',
        'decimalPlaces': '2',
      });
      expect(field.labelFor('ar'), 'الخطورة');
      expect(field.labelFor('en'), 'Severity');
      expect(field.minValue, 1.5);
      expect(field.decimalPlaces, 2);
      expect(field.isAllowed('MINOR'), isTrue);
      expect(
        field.isAllowed('MAJOR'),
        isFalse,
        reason: 'allow-list wins over options',
      );

      final open = IssueField.fromJson({
        'fieldCode': 'FREE',
        'options': [
          {'code': 'A', 'labelEn': 'A'},
        ],
      });
      expect(open.isAllowed('A'), isTrue);
      expect(open.isAllowed('B'), isFalse);
      final noOptions = IssueField.fromJson({'fieldCode': 'FREE'});
      expect(
        noOptions.isAllowed('ANY'),
        isTrue,
        reason: 'no options means unrestricted',
      );
      expect(noOptions.labelFor('ar'), '');
      expect(field.toJson()['fieldCode'], 'SEVERITY');
    });

    test('measurement band contains and labels', () {
      final band = MeasurementBand.fromJson({
        'fieldCode': 'MEASUREMENT',
        'unitCode': 'mm',
        'direction': 'LOWER_IS_BETTER',
        'minValue': 0,
        'maxValue': 5,
        'resultCode': 'DEFECT_FOUND',
        'defaultScore': 20,
        'labelEn': 'Worn',
        'labelAr': 'بالٍ',
      });
      expect(band.contains(0), isTrue);
      expect(band.contains(5), isTrue);
      expect(band.contains(5.1), isFalse);
      expect(band.contains(-0.1), isFalse);
      expect(band.labelFor('ar'), 'بالٍ');
      expect(band.labelFor('en'), 'Worn');

      final open = MeasurementBand.fromJson({'fieldCode': 'X'});
      expect(
        open.contains(-999),
        isTrue,
        reason: 'unbounded band contains everything',
      );
      expect(open.unitCode, isNull);
      expect(open.labelFor('en'), '');
    });
  });

  group('assessment models', () {
    test('issue value and measurement omit nulls in toJson', () {
      final value = IssueValue.fromJson({
        'fieldCode': 'SEVERITY',
        'optionValueCode': 'MAJOR',
        'numericValue': '3.5',
      });
      expect(value.numericValue, 3.5);
      expect(value.toJson().containsKey('textValue'), isFalse);
      expect(value.toJson()['optionValueCode'], 'MAJOR');

      final measurement = Measurement.fromJson({
        'fieldCode': 'MEASUREMENT',
        'valueIndex': 'FL',
        'numericValue': 4,
        'unitCode': 'mm',
      });
      expect(measurement.numericValue, 4.0);
      expect(measurement.toJson()['valueIndex'], 'FL');
      expect(Measurement.fromJson({'fieldCode': 'M'}).toJson(), {
        'fieldCode': 'M',
      });
    });

    test('assessment full and minimal payloads', () {
      final assessment = Assessment.fromJson({
        'id': 'a1',
        'itemCode': 'BRK-01',
        'resultCode': 'DEFECT_FOUND',
        'score': 40,
        'clientRevision': 3,
        'serverRevision': 5,
        'version': 2,
        'issueValues': [
          {'fieldCode': 'SEVERITY', 'optionValueCode': 'MAJOR'},
        ],
        'measurements': [
          {'fieldCode': 'MEASUREMENT', 'numericValue': 2},
        ],
        'evidence': [
          {'id': 'e1', 'type': 'PHOTO', 'status': 'VERIFIED'},
        ],
        'reportLine': 'Brake pads worn',
      });
      expect(assessment.issueValues.single.optionValueCode, 'MAJOR');
      expect(assessment.evidence.single.isPhoto, isTrue);
      expect(assessment.toJson()['reportLine'], 'Brake pads worn');

      final bare = Assessment.fromJson({'itemCode': 'X'});
      expect(bare.id, isNull);
      expect(bare.score, isNull);
      expect(bare.issueValues, isEmpty);
      expect(bare.toJson().containsKey('reportLine'), isFalse);
    });

    test('assessment request toJson carries nulls explicitly', () {
      const request = AssessmentRequest(
        baseVersion: 1,
        clientRevision: 9,
        resultCode: 'DEFECT_FOUND',
        score: 40,
      );
      expect(request.toJson()['score'], 40);
      expect(request.toJson()['notesEn'], isNull);
      expect(request.toJson()['issueValues'], isEmpty);
    });
  });

  group('checklist item resolution', () {
    ChecklistItem item(Map<String, dynamic> extra) => ChecklistItem.fromJson({
      'itemCode': 'BRK-01',
      'itemVersionId': 'v1',
      'categoryCode': 'BRK',
      'labelEn': 'Brake',
      'labelAr': 'فرامل',
      'instructionEn': 'Press',
      'instructionAr': 'اضغط',
      'standardSpecEn': 'Min 3mm',
      ...extra,
    });

    test('label/instruction/spec resolution chains', () {
      final localized = item({
        'label': 'Freno',
        'instruction': 'Presione',
        'standardSpec': 'Mín 3mm',
      });
      expect(localized.labelFor('es'), 'Freno');
      expect(localized.labelFor('ar'), 'فرامل');
      expect(localized.labelFor('en'), 'Brake');
      expect(localized.instructionFor('es'), 'Presione');
      expect(localized.instructionFor('ar'), 'اضغط');
      expect(localized.standardSpecFor('fr'), 'Mín 3mm');

      final bare = item({});
      expect(bare.labelFor('fr'), 'Brake', reason: 'no direct label -> en');
      expect(bare.instructionFor('fr'), 'Press');
      expect(
        bare.standardSpecFor('ar'),
        'Min 3mm',
        reason: 'ar spec missing -> en spec',
      );

      final noEn = ChecklistItem.fromJson({
        'itemCode': 'X',
        'labelEn': '',
        'labelAr': 'عام',
      });
      expect(
        noEn.labelFor('en'),
        'عام',
        reason: 'blank en label falls back to ar',
      );
      expect(noEn.instructionFor('en'), isNull);
    });

    test('field lookup, band lookup and toJson conditionals', () {
      final parsed = item({
        'issueFields': [
          {'fieldCode': 'SEVERITY', 'labelEn': 'Severity'},
        ],
        'measurementBands': [
          {
            'fieldCode': 'MEASUREMENT',
            'minValue': 0,
            'maxValue': 3,
            'resultCode': 'DEFECT_FOUND',
            'labelEn': 'Worn',
          },
          {
            'fieldCode': 'MEASUREMENT',
            'minValue': 3,
            'resultCode': 'NO_ISSUE_OBSERVED',
          },
        ],
        'assessment': {'itemCode': 'BRK-01', 'resultCode': 'DEFECT_FOUND'},
      });
      expect(parsed.field('SEVERITY')?.labelEn, 'Severity');
      expect(parsed.field('NOPE'), isNull);
      expect(parsed.bandForValue(2)?.resultCode, 'DEFECT_FOUND');
      expect(parsed.bandForValue(99)?.resultCode, 'NO_ISSUE_OBSERVED');
      final json = parsed.toJson();
      expect(json.containsKey('label'), isFalse);
      expect(json['assessment'], isNotNull);
      expect(item({}).toJson()['assessment'], isNull);
    });

    test('checklist aggregates and lookups', () {
      final checklist = Checklist.fromJson({
        'job': {'id': 'j1', 'reference': 'R1', 'status': 'IN_PROGRESS'},
        'pinned': {'templateVersionId': 'tv1', 'templateVersionNo': 2},
        'categories': [
          {'code': 'BRK', 'nameEn': 'Brakes', 'nameAr': 'فرامل'},
        ],
        'items': [
          {'itemCode': 'BRK-01', 'categoryCode': 'BRK'},
          {'itemCode': 'TYR-01', 'categoryCode': 'TYR'},
        ],
        'progress': {'completed': 1, 'total': 2},
        'serverRevision': 7,
        'reviewComments': [
          {'itemCode': 'BRK-01', 'comment': 'redo'},
          'junk',
        ],
      });
      expect(checklist.completed, 1);
      expect(checklist.total, 2);
      expect(checklist.itemsForCategory('BRK').single.itemCode, 'BRK-01');
      expect(checklist.item('TYR-01')?.categoryCode, 'TYR');
      expect(checklist.item('NOPE'), isNull);
      expect(checklist.reviewComments.length, 1, reason: 'non-map comments filtered');
      expect(checklist.pinned?.templateVersionNo, 2);
      expect(checklist.toJson()['serverRevision'], 7);

      final bare = Checklist.fromJson({'job': {}});
      expect(bare.pinned, isNull);
      expect(bare.reviewComments, isEmpty);
    });
  });

  group('summary review and completion models', () {
    test('blocker message resolution incl. string-shaped entries', () {
      final summary = Summary.fromJson({
        'jobId': 'j1',
        'status': 'IN_PROGRESS',
        'itemsAssessed': 1,
        'itemsTotal': 2,
        'blockers': [
          {
            'code': 'SIGNATURE_MISSING',
            'messageEn': 'Sign',
            'messageAr': 'وقّع',
          },
          'plain string blocker',
        ],
        'warnings': <dynamic>[],
      });
      expect(summary.isComplete, isFalse);
      expect(summary.blockers.first.messageFor('ar'), 'وقّع');
      expect(summary.blockers.first.messageFor('en'), 'Sign');
      expect(summary.blockers.last.messageEn, 'plain string blocker');
      expect(summary.blockers.last.itemCode, isNull);
      expect(summary.hasVehiclePhoto, isFalse);
      expect(summary.toJson()['itemsTotal'], 2);

      final complete = Summary.fromJson({
        'jobId': 'j1',
        'itemsAssessed': 2,
        'itemsTotal': 2,
        'hasVehiclePhoto': true,
      });
      expect(complete.isComplete, isTrue);
      expect(complete.hasVehiclePhoto, isTrue);
    });

    test('review readiness and findings passthrough', () {
      final review = Review.fromJson({
        'jobId': 'j1',
        'status': 'PENDING_REVIEW',
        'blockers': <dynamic>[],
        'findings': [
          {'itemCode': 'BRK-01', 'resultCode': 'DEFECT_FOUND'},
        ],
      });
      expect(review.ready, isTrue);
      expect(review.findings.single['itemCode'], 'BRK-01');
      final blocked = Review.fromJson({
        'jobId': 'j1',
        'blockers': [
          {'code': 'X', 'messageEn': 'm'},
        ],
      });
      expect(blocked.ready, isFalse);
    });

    test('complete result parses blockers defensively', () {
      final result = CompleteResult.fromJson({
        'jobId': 'j1',
        'status': 'PENDING_REVIEW',
        'completedAt': '2026-01-01',
        'score': 82,
        'gradeCode': 'B',
        'safetyCapApplied': true,
        'blockers': <dynamic>[],
      });
      expect(result.score, 82);
      expect(result.safetyCapApplied, isTrue);
      expect(result.toJson()['gradeCode'], 'B');
      expect(CompleteResult.fromJson({}).score, isNull);
    });

    test('signature models and request', () {
      final signature = Signature.fromJson({
        'jobId': 'j1',
        'signerName': 'Tech',
        'signedAt': '2026-01-01',
        'signatureHash': 'abc',
      });
      expect(signature.method, isNull);
      expect(signature.toJson()['signerName'], 'Tech');

      const request = SignatureRequest(
        signerName: 'Tech',
        signatureBase64: 'aGVsbG8=',
        deviceId: 'dev-1',
        method: 'DRAWN',
        mime: 'image/png',
      );
      expect(request.toJson()['method'], 'DRAWN');
      expect(const CompleteRequest(clientRevision: 4).toJson(), {
        'clientRevision': 4,
      });
    });
  });

  group('evidence and sync models', () {
    test('evidence parsing, captions and type flags', () {
      final photo = Evidence.fromJson({
        'id': 'e1',
        'jobId': 'j1',
        'itemCode': 'BRK-01',
        'type': 'PHOTO',
        'status': 'VERIFIED',
        'mime': 'image/jpeg',
        'bytes': '2048',
        'captionEn': 'Front',
        'captionAr': 'أمامي',
        'posterAvailable': 1,
      });
      expect(photo.bytes, 2048);
      expect(photo.isPhoto, isTrue);
      expect(photo.isVideo, isFalse);
      expect(photo.posterAvailable, isTrue);
      expect(photo.captionFor('ar'), 'أمامي');
      expect(photo.captionFor('en'), 'Front');
      expect(photo.toJson()['type'], 'PHOTO');

      final video = Evidence.fromJson({'id': 'e2', 'type': 'VIDEO'});
      expect(video.isVideo, isTrue);
      expect(video.captionFor('ar'), isNull);
      expect(Evidence.fromJson({'type': 'DOCUMENT'}).isDocument, isTrue);
    });

    test('evidence init/complete request payloads', () {
      const init = EvidenceInitRequest(
        type: 'PHOTO',
        mime: 'image/jpeg',
        bytes: 10,
        sha256: 'abc',
        capturedAt: '2026-01-01T00:00:00',
        captureSource: 'CAMERA',
      );
      expect(init.toJson()['captureSource'], 'CAMERA');
      expect(init.toJson()['posterBase64'], isNull);
      const complete = EvidenceCompleteRequest(captionEn: 'c');
      expect(complete.toJson(), {
        'captionEn': 'c',
        'captionAr': null,
        'posterBase64': null,
      });
    });

    test('vehicle photo model and init request', () {
      final photo = VehiclePhoto.fromJson({
        'id': 'p1',
        'status': 'READY',
        'mime': 'image/webp',
        'bytes': '99',
      });
      expect(photo.bytes, 99);
      expect(photo.sha256, isNull);
      expect(photo.toJson()['status'], 'READY');

      const init = VehiclePhotoInitRequest(
        mime: 'image/png',
        bytes: 5,
        sha256: 'xyz',
        capturedAt: '2026-01-01',
        captureSource: 'CAMERA',
      );
      expect(init.toJson()['mime'], 'image/png');
      expect(init.toJson().containsKey('deviceId'), isTrue);
    });

    test('sync mutation/result round trips', () {
      final mutation = SyncMutation.fromRequest(
        idempotencyKey: 'k1',
        itemCode: 'BRK-01',
        request: const AssessmentRequest(
          baseVersion: 2,
          clientRevision: 7,
          resultCode: 'DEFECT_FOUND',
          score: 40,
          issueValues: [
            IssueValue(
              fieldCode: 'SEVERITY',
              valueIndex: null,
              optionValueCode: 'MAJOR',
              numericValue: null,
              unitCode: null,
              textValue: null,
            ),
          ],
        ),
      );
      expect(mutation.baseVersion, 2);
      expect(mutation.toJson()['resultCode'], 'DEFECT_FOUND');

      final parsed = SyncMutation.fromJson({
        'idempotencyKey': 'k2',
        'itemCode': 'TYR-01',
        'baseVersion': '1',
        'clientRevision': 3,
        'resultCode': 'NO_ISSUE_OBSERVED',
        'measurements': [
          {'fieldCode': 'MEASUREMENT', 'numericValue': 6},
        ],
      });
      expect(parsed.baseVersion, 1);
      expect(parsed.measurements.single.numericValue, 6.0);

      final result = SyncResult.fromJson({
        'applied': [
          {'itemCode': 'A'},
          {'itemCode': 'B'},
        ],
        'conflicts': [
          {'itemCode': 'BRK-01', 'clientRevision': 3, 'serverRevision': 4},
        ],
        'jobVersion': 9,
      });
      expect(result.applied, 2, reason: 'list payload counts entries');
      expect(result.hasConflicts, isTrue);
      expect(result.conflicts.single.serverRevision, 4);

      final counted = SyncResult.fromJson({
        'applied': 5,
        'conflicts': <dynamic>[],
      });
      expect(counted.applied, 5);
      expect(counted.hasConflicts, isFalse);

      final conflict = Conflict.fromJson({'itemCode': 'X'});
      expect(conflict.serverPayloadJson, isNull);
      expect(conflict.toJson()['itemCode'], 'X');

      final server = ServerConflict.fromJson({
        'itemCode': 'BRK-01',
        'clientRevision': '8',
        'state': 'OPEN',
      });
      expect(server.clientRevision, 8);
      expect(server.createdAt, isNull);
    });

    test('sync request toJson', () {
      const request = SyncRequest(clientRevision: 4, mutations: []);
      expect(request.toJson(), {'clientRevision': 4, 'mutations': <dynamic>[]});
    });
  });

  group('api field errors and notification page', () {
    test('listFromProblem, listFromBody and fromFailure', () {
      final parsed = ApiFieldError.listFromProblem({
        'errors': [
          {
            'field': 'name',
            'code': 'REQUIRED',
            'messageEn': 'Required',
            'messageAr': 'مطلوب',
          },
        ],
      });
      expect(parsed.single.field, 'name');
      expect(parsed.single.messageFor('ar'), 'مطلوب');
      expect(parsed.single.messageFor('en'), 'Required');
      expect(parsed.single.toJson()['code'], 'REQUIRED');

      expect(ApiFieldError.listFromProblem({}), isEmpty);
      expect(ApiFieldError.listFromBody('not-a-map'), isEmpty);
      expect(
        ApiFieldError.listFromBody({
          'errors': [
            {'field': 'x', 'code': 'BAD', 'messageEn': 'bad', 'messageAr': ''},
          ],
        }).single.code,
        'BAD',
      );
      expect(ApiFieldError.fromFailure(Object()), isEmpty);
      final fromFailure = ApiFieldError.fromFailure(
        const ApiFailure(
          code: 'VALIDATION_FAILED',
          messageKey: 'error.validation.failed',
          errors: [
            {
              'field': 'name',
              'code': 'REQUIRED',
              'messageEn': 'Required',
              'messageAr': 'مطلوب',
            },
          ],
        ),
      );
      expect(fromFailure.single.messageFor('ar'), 'مطلوب');
    });

    test('notification page parsing and hasMore', () {
      final page = NotificationPage.fromJson({
        'items': [
          {'id': 'n1'},
          'junk',
          {'id': 'n2'},
        ],
        'page': 0,
        'size': 2,
        'total': 5,
        'totalPages': 3,
        'unread': 4,
      });
      expect(page.items.length, 2, reason: 'non-map rows filtered');
      expect(page.hasMore, isTrue);
      expect(page.unread, 4);

      final last = NotificationPage.fromJson({'page': 2, 'totalPages': 3});
      expect(last.hasMore, isFalse);
      expect(last.items, isEmpty);
    });
  });
}
