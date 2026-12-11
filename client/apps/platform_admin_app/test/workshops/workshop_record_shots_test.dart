import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/workshops/workshop_record_page.dart';
import 'package:platform_admin_app/src/platform_api.dart';
import 'package:platform_admin_app/src/platform_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'workshop_record_test.dart';
import 'workshops_test.dart';

class _ShotRecordApi implements PlatformAdminApi {
  _ShotRecordApi({this.future, this.error});

  final Future<HierarchyWorkshop>? future;
  final Object? error;

  @override
  Future<HierarchyWorkshop> workshopDetail(String workshopId) async {
    if (error != null) throw error!;
    if (future != null) return future!;
    return w3aHierarchyFixture.workshops.first;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected: ${invocation.memberName}');
}

void main() {
  final okOverrides = platformBaseOverrides(
    messages: workshopRecordTestMessages,
    extra: [
      platformApiProvider.overrideWithValue(_ShotRecordApi()),
      auditEventsProvider.overrideWith((ref) async => w3bAuditFixture),
    ],
  );

  testWidgets('workshop_record_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_390.png');
  });

  testWidgets('workshop_record_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_390_rtl.png');
  });

  testWidgets('workshop_record_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_390_200.png');
  });

  testWidgets('workshop_record_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_768.png');
  });

  testWidgets('workshop_record_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_1024.png');
  });

  testWidgets('workshop_record_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_1440.png');
  });

  testWidgets('workshop_record_loading', (tester) async {
    final completer = Completer<HierarchyWorkshop>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: workshopRecordTestMessages,
        extra: [
          platformApiProvider.overrideWithValue(
            _ShotRecordApi(future: completer.future),
          ),
          auditEventsProvider.overrideWith((ref) async => w3bAuditFixture),
        ],
      ),
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_loading.png');
  });

  testWidgets('workshop_record_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: workshopRecordTestMessages,
        extra: [
          platformApiProvider.overrideWithValue(
            _ShotRecordApi(error: StateError('net')),
          ),
          auditEventsProvider.overrideWith((ref) async => w3bAuditFixture),
        ],
      ),
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_error.png');
  });

  testWidgets('workshop_record_not_found', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: workshopRecordTestMessages,
        extra: [
          platformApiProvider.overrideWithValue(
            _ShotRecordApi(
              error: DioException(
                requestOptions: RequestOptions(path: '/workshops/missing'),
                response: Response(
                  requestOptions: RequestOptions(path: '/workshops/missing'),
                  statusCode: 404,
                ),
              ),
            ),
          ),
          auditEventsProvider.overrideWith((ref) async => w3bAuditFixture),
        ],
      ),
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'missing'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_not_found.png');
  });

  testWidgets('workshop_record_staff', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1', initialTab: 'staff'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_staff.png');
  });

  testWidgets('workshop_record_staff_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1', initialTab: 'staff'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_staff_390.png');
  });

  testWidgets('workshop_record_activity', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(
        workshopId: 'ws-1',
        initialTab: 'activity',
      ),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_activity.png');
  });

  testWidgets('workshop_record_add_admin_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1', initialTab: 'staff'),
    );
    await tester.tap(find.byKey(const Key('workshop-add-admin-btn')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_add_admin_sheet.png');
  });

  testWidgets('workshop_record_deactivate_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: okOverrides,
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    await tester.tap(find.byKey(const Key('workshop-record-toggle-status')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/workshop_record_deactivate_sheet.png');
  });
}
