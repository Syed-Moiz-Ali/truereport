/// M2-02 vocabulary freeze: client domain mirrors must equal the
/// canonical server status sets (shared/taxonomy/*Statuses.java).
/// Lives in the auth package tests because packages/domain has no test
/// harness of its own (same precedent as domain_v2_test.dart).
library;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('taxonomy mirrors match canonical server sets', () {
    test('job statuses', () {
      expect(JobStatuses.all, <String>[
        'DRAFT',
        'SCHEDULED',
        'ASSIGNED',
        'IN_PROGRESS',
        'PENDING_REVIEW',
        'APPROVED',
        'PUBLISHED',
        'REJECTED',
        'CANCELLED',
        'CLOSED',
      ]);
      expect(JobStatuses.all, isNot(contains('COMPLETED')));
    });

    test('template statuses', () {
      expect(TemplateStatuses.all.toSet(), <String>{
        'ACTIVE',
        'DRAFT',
        'PENDING_APPROVAL',
        'PUBLISHED',
        'RETIRED',
      });
    });

    test('report statuses', () {
      expect(ReportStatuses.all.toSet(), <String>{
        'QUEUED',
        'GENERATING',
        'READY',
        'FAILED',
        'PENDING',
      });
    });

    test('link statuses', () {
      expect(LinkStatuses.all.toSet(), <String>{
        'PENDING',
        'PENDING_CONSENT',
        'ACTIVE',
        'REVOKED',
      });
    });

    test('delivery statuses', () {
      expect(DeliveryStatuses.all.toSet(), <String>{
        'QUEUED',
        'SENT',
        'DELIVERED',
        'FAILED',
        'RETRY_PENDING',
        'DEAD_LETTER',
      });
      expect(DeliveryStatuses.all, isNot(contains('SENDING')));
    });
  });
}
