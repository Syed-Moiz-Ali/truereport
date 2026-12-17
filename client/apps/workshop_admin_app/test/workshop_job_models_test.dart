import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

void main() {
  group('CleanJob.warnings', () {
    Map<String, dynamic> base() => <String, dynamic>{
      'id': 'job-1',
      'reference': 'JOB-1',
      'status': 'ASSIGNED',
      'customerName': 'QA',
      'vehicleMake': 'Toyota',
      'vehicleModel': 'Yaris',
    };

    test('parses duplicate-VIN warnings', () {
      final job = CleanJob.fromJson({
        ...base(),
        'warnings': ['DUPLICATE_VIN'],
      });
      expect(job.warnings, ['DUPLICATE_VIN']);
    });

    test('defaults to empty when absent', () {
      final job = CleanJob.fromJson(base());
      expect(job.warnings, isEmpty);
    });

    test('ignores blank and non-string entries', () {
      final job = CleanJob.fromJson({
        ...base(),
        'warnings': ['DUPLICATE_VIN', '', '  ', 7, null],
      });
      expect(job.warnings, ['DUPLICATE_VIN']);
    });
  });

  group('CleanJob.source', () {
    Map<String, dynamic> base() => <String, dynamic>{
      'id': 'job-1',
      'reference': 'JOB-1',
      'status': 'ASSIGNED',
      'customerName': 'QA',
      'vehicleMake': 'Toyota',
      'vehicleModel': 'Yaris',
    };

    test('parses source and creator additively', () {
      final job = CleanJob.fromJson({
        ...base(),
        'source': 'TECHNICIAN',
        'createdByName': 'Tech A',
      });
      expect(job.source, 'TECHNICIAN');
      expect(job.createdByName, 'Tech A');
    });

    test('defaults to null when an old server omits them', () {
      final job = CleanJob.fromJson(base());
      expect(job.source, isNull);
      expect(job.createdByName, isNull);
    });
  });
}
