import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

/// FULLTEST S4 (workshop): HttpAdminApi over a recording fake ApiClient —
/// every method's endpoint, request body/query/headers and response
/// parsing, including publish idempotency-key reuse while in flight.
class _Call {
  _Call(
    this.method,
    this.path, {
    this.body,
    this.query,
    this.headers,
    this.form,
  });
  final String method;
  final String path;
  final Object? body;
  final Map<String, dynamic>? query;
  final Map<String, String>? headers;
  final FormData? form;
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient()
    : super(
        config: const ApiConfig(baseUrl: 'http://test', environment: 'test'),
      );

  final List<_Call> calls = [];
  Object? response = <String, dynamic>{};
  List<int> bytesResponse = [1, 2, 3];
  Completer<void>? gate;

  Future<Object?> _respond(_Call call) async {
    calls.add(call);
    if (gate != null) {
      await gate!.future;
    }
    return response;
  }

  @override
  Future<dynamic> getDynamic(String path, {Map<String, dynamic>? query}) =>
      _respond(_Call('GET', path, query: query));

  @override
  Future<dynamic> postDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) =>
      _respond(_Call('POST', path, body: body, query: query, headers: headers));

  @override
  Future<dynamic> putDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) =>
      _respond(_Call('PUT', path, body: body, query: query, headers: headers));

  @override
  Future<dynamic> postForm(String path, FormData form) =>
      _respond(_Call('POST', path, form: form));

  @override
  Future<List<int>> getBytes(String path, {Map<String, dynamic>? query}) async {
    calls.add(_Call('GET', path, query: query));
    return bytesResponse;
  }

  _Call get last => calls.last;
}

Map<String, dynamic> accountJson() => {
  'userId': 'u1',
  'displayName': 'Admin One',
  'email': 'a@test',
  'emailMasked': 'a***@test',
  'role': 'WORKSHOP_ADMIN',
  'status': 'ACTIVE',
  'workshopId': 'w1',
  'primary': true,
};

Map<String, dynamic> categoryJson() => {
  'id': 'c1',
  'slug': 'brakes',
  'status': 'ACTIVE',
  'sortOrder': 1,
  'labelEn': 'Brakes',
  'labelAr': 'فرامل',
  'itemCount': 2,
};

Map<String, dynamic> itemSummaryJson() => {
  'id': 'i1',
  'stableCode': 'BRK-01',
  'categoryId': 'c1',
  'status': 'PUBLISHED',
  'currentVersion': 1,
  'labelEn': 'Brake',
  'labelAr': 'فرامل',
};

Map<String, dynamic> itemVersionJson() => {
  'id': 'v1',
  'versionNo': 1,
  'status': 'DRAFT',
  'translations': <String, dynamic>{},
};

Map<String, dynamic> cleanJobJson() => {
  'id': 'j1',
  'reference': 'JOB-1',
  'status': 'DRAFT',
  'version': 3,
  'templateVersionId': 'tv1',
  'customerName': 'Owner',
  'vehicleMake': 'Toyota',
  'vehicleModel': 'Yaris',
};

Map<String, dynamic> templateDetailJson() => {
  'id': 't1',
  'name': 'Tpl',
  'serviceType': 'FULL',
  'status': 'DRAFT',
  'versions': <dynamic>[],
  'draft': null,
};

void main() {
  late _FakeApiClient fake;
  late HttpAdminApi api;

  setUp(() {
    fake = _FakeApiClient();
    api = HttpAdminApi(fake, const ApiEndpoints(baseUrl: 'http://test'));
  });

  group('account and hierarchy endpoints', () {
    test('hierarchy passes trimmed search and status query', () async {
      fake.response = {
        'workshops': <dynamic>[],
        'totalWorkshops': 0,
        'totalAccounts': 0,
      };
      await api.hierarchy(search: '  workshop ', status: 'ACTIVE');
      expect(fake.last.query, {'search': 'workshop', 'status': 'ACTIVE'});
      await api.hierarchy();
      expect(fake.last.query, isEmpty);
    });

    test('workshop detail parses nested accounts', () async {
      fake.response = {
        'id': 'w1',
        'name': 'Workshop A',
        'status': 'ACTIVE',
        'memberCount': 1,
        'admins': [accountJson()],
        'technicians': <dynamic>[],
        'pendingInvitations': <dynamic>[],
      };
      final detail = await api.workshopDetail('w1');
      expect(detail.admins.single.userId, 'u1');
      expect(fake.last.path, contains('w1'));
    });

    test(
      'create/reset/disable/reactivate/transfer send expected bodies',
      () async {
        fake.response = accountJson();
        await api.createUser(
          email: 'x@test',
          displayName: 'X',
          temporaryPassword: 'pw',
          role: 'WORKSHOP_ADMIN',
          workshopId: 'w1',
        );
        expect((fake.last.body as Map)['role'], 'WORKSHOP_ADMIN');
        expect(fake.last.headers?['Idempotency-Key'], isNotNull);

        await api.createTechnician(
          email: 't@test',
          displayName: 'T',
          initialPassword: 'pw',
        );
        expect((fake.last.body as Map)['initialPassword'], 'pw');

        await api.resetPlatformPassword('u9', 'NewPw#2026!');
        expect(fake.last.path, contains('u9'));
        expect((fake.last.body as Map)['newPassword'], 'NewPw#2026!');

        await api.resetTechnicianPassword('u9', 'NewPw#2026!');
        await api.disableUser('u9', 'misconduct');
        expect((fake.last.body as Map)['reason'], 'misconduct');
        await api.reactivateUser('u9', 'back');
        await api.transferUser('u9', 'w2', 'move');
        expect((fake.last.body as Map)['workshopId'], 'w2');
      },
    );

    test('audit events and staff lists parse', () async {
      fake.response = [
        {'id': 'a1', 'action': 'CREATED', 'occurredAt': '2026-01-01'},
      ];
      final events = await api.auditEvents();
      expect(events.single.action, 'CREATED');

      fake.response = [
        {
          'userId': 'u2',
          'displayName': 'Tech',
          'role': 'TECHNICIAN',
          'status': 'ACTIVE',
        },
      ];
      final staff = await api.staff();
      expect(staff.single.userId, 'u2');
    });
  });

  group('master data endpoints', () {
    test('category create/update/retire and list', () async {
      fake.response = [categoryJson()];
      expect((await api.categories()).single.slug, 'brakes');

      fake.response = categoryJson();
      final created = await api.createCategory('brakes', 'Brakes', 'فرامل');
      expect(created.id, 'c1');
      expect((fake.last.body as Map)['slug'], 'brakes');

      final updated = await api.updateCategory(
        'c1',
        'brakes',
        'Brakes',
        'فرامل',
        3,
        'ACTIVE',
      );
      expect(updated.sortOrder, 1);
      expect((fake.last.body as Map)['status'], 'ACTIVE');

      await api.retireCategory('c1');
      expect(fake.last.method, 'POST');
    });

    test('items queries, detail, create, draft, translation, rules, publish, retire', () async {
      fake.response = [itemSummaryJson()];
      final items = await api.items(
        search: ' brake ',
        categoryId: 'c1',
        status: 'PUBLISHED',
      );
      expect(items.single.stableCode, 'BRK-01');
      expect(fake.last.query, {
        'search': 'brake',
        'categoryId': 'c1',
        'status': 'PUBLISHED',
      });

      fake.response = {
        'item': itemSummaryJson(),
        'versions': [itemVersionJson()],
      };
      expect((await api.itemDetail('i1')).draft?.id, 'v1');
      expect((await api.itemDetail('i1')).versions.single.id, 'v1');

      fake.response = {
        'item': itemSummaryJson(),
        'versions': [itemVersionJson()],
      };
      const newItem = NewItem(
        stableCode: 'BRK-02',
        categoryId: 'c1',
        labelEn: 'Brake',
        labelAr: 'فرامل',
        instructionEn: 'Press',
        instructionAr: 'اضغط',
        resultOptions: ['DEFECT_FOUND'],
        reasonCodes: [],
        equipmentIds: [],
        noteRequirement: 'OPTIONAL',
        evidenceRequirement: 'NONE',
        minPhotos: 1,
        sampleData: false,
      );
      await api.createItem(newItem);
      expect((fake.last.body as Map)['stableCode'], 'BRK-02');

      fake.response = {
        'item': itemSummaryJson(),
        'versions': [itemVersionJson()],
      };
      await api.createDraft('i1');

      fake.response = itemVersionJson();
      final translation = await api.updateTranslation(
        'i1',
        'v1',
        'ar',
        'فرامل',
        'اضغط',
      );
      expect(translation.id, 'v1');
      expect((fake.last.body as Map)['label'], 'فرامل');

      const rules = ItemRules(
        resultOptions: ['DEFECT_FOUND'],
        reasonCodes: [],
        equipmentIds: [],
        noteRequirement: 'REQUIRED',
        evidenceRequirement: 'REQUIRED_MIN_N',
        minPhotos: 2,
      );
      await api.updateRules('i1', 'v1', rules);
      expect((fake.last.body as Map)['minPhotos'], 2);

      await api.publish('i1', 'v1');
      fake.response = itemSummaryJson();
      final retired = await api.retireItem('i1');
      expect(retired.id, 'i1');
    });

    test('reasons, equipment, dropdowns and guide images', () async {
      fake.response = [
        {'id': 'r1', 'code': 'WORN', 'labelEn': 'Worn'},
      ];
      expect((await api.reasons()).single.code, 'WORN');
      fake.response = {'id': 'r2', 'code': 'CRACKED', 'labelEn': 'Cracked'};
      expect(
        (await api.createReason('CRACKED', 'Cracked', 'مكسور')).code,
        'CRACKED',
      );

      fake.response = [
        {'id': 'e1', 'code': 'LIFT', 'labelEn': 'Lift'},
      ];
      expect((await api.equipment()).single.code, 'LIFT');
      fake.response = {'id': 'e2', 'code': 'JACK', 'labelEn': 'Jack'};
      expect((await api.createEquipment('JACK', 'Jack', 'رافعة')).code, 'JACK');

      fake.response = [
        {
          'id': 'd1',
          'code': 'ISSUE_TYPE',
          'values': [
            {'id': 'v1', 'code': 'WORN', 'labelEn': 'Worn'},
          ],
        },
      ];
      expect((await api.dropdowns()).single.values.single.code, 'WORN');
      fake.response = {'id': 'd2', 'code': 'X', 'values': <dynamic>[]};
      expect((await api.createDropdown('X', 'X', 'x')).code, 'X');
      fake.response = {'id': 'v9', 'code': 'Y', 'labelEn': 'Why'};
      expect((await api.addDropdownValue('d1', 'Y', 'Why', 'لماذا')).id, 'v9');

      fake.response = [
        {'id': 'g1', 'mime': 'image/png', 'bytes': 10, 'contentUrl': '/u'},
      ];
      expect((await api.guideImages()).single.id, 'g1');
      fake.response = {'id': 'g2', 'mime': 'image/png', 'bytes': 3};
      final uploaded = await api.uploadGuideImage(
        bytes: [1, 2, 3],
        filename: 'g.png',
        altEn: 'Alt',
        altAr: 'بديل',
      );
      expect(uploaded.id, 'g2');
      expect(fake.last.form, isNotNull);
      final fieldNames = fake.last.form!.fields.map((e) => e.key).toList();
      expect(fieldNames, containsAll(<String>['altEn', 'altAr']));
      expect(fieldNames, isNot(contains('licenceNote')));
      fake.response = {'id': 'g3', 'mime': 'image/png', 'bytes': 1};
      await api.uploadGuideImage(
        bytes: [1],
        filename: 'g.png',
        altEn: 'A',
        altAr: 'B',
        licenceNote: 'CC0',
      );
      expect(fake.last.form!.fields.map((e) => e.key), contains('licenceNote'));

      final bytes = await api.guideImageBytes('g1');
      expect(bytes, [1, 2, 3]);
      fake.response = {'id': 'g1', 'status': 'RETIRED'};
      expect((await api.retireGuideImage('g1')).status, 'RETIRED');
    });
  });

  group('template and report endpoints', () {
    test('templates list/detail/create/clone/draft/publish/retire', () async {
      fake.response = [
        {'id': 't1', 'name': 'Tpl', 'serviceType': 'FULL', 'status': 'ACTIVE'},
      ];
      expect((await api.templates()).single.id, 't1');
      expect(fake.last.query, {'includePlatform': 'true'});
      await api.templates(includePlatform: false);
      expect(fake.last.query, isEmpty);

      fake.response = templateDetailJson();
      expect((await api.templateDetail('t1')).name, 'Tpl');

      final created = await api.createTemplate(
        name: 'New',
        description: 'd',
        serviceType: 'FULL',
        vehicleType: 'CAR',
      );
      expect(created.id, 't1');
      expect((fake.last.body as Map)['serviceType'], 'FULL');

      await api.cloneTemplate('t1');
      await api.createTemplateDraft('t1');

      fake.response = templateDetailJson();
      await api.saveTemplateDraft(
        id: 't1',
        name: 'Tpl',
        serviceType: 'FULL',
        items: const [],
        categories: null,
      );
      expect(
        (fake.last.body as Map).containsKey('categories'),
        isFalse,
        reason: 'null categories omitted from the draft body',
      );

      await api.publishTemplate('t1');
      await api.retireTemplate('t1');
      expect(fake.last.method, 'POST');
    });

    test('template versions, options, available and detail', () async {
      fake.response = [
        {
          'versionId': 'v1',
          'templateId': 't1',
          'templateName': 'Tpl',
          'versionNo': 1,
        },
      ];
      expect((await api.templateVersionOptions()).single.versionId, 'v1');

      fake.response = {
        'id': 'v1',
        'versionNo': 1,
        'status': 'DRAFT',
        'categories': <dynamic>[],
        'items': <dynamic>[],
      };
      expect((await api.templateVersion('t1', 'v1')).status, 'DRAFT');

      fake.response = [
        {
          'versionId': 'v1',
          'templateId': 't1',
          'code': 'C',
          'scope': 'PLATFORM',
          'name': 'Tpl',
          'versionNo': 1,
          'itemCount': 3,
        },
      ];
      expect((await api.availableTemplates()).single.itemCount, 3);

      fake.response = {
        'versionId': 'v1',
        'templateId': 't1',
        'code': 'C',
        'name': 'Tpl',
        'versionNo': 1,
        'status': 'PUBLISHED',
        'items': <dynamic>[],
      };
      expect((await api.templateVersionDetail('v1')).status, 'PUBLISHED');
    });

    test('report admin, link actions and pdf bytes', () async {
      fake.response = {
        'reportId': 'r1',
        'jobId': 'j1',
        'generationStatus': 'READY',
        'reportReady': true,
      };
      final report = await api.report('j1');
      expect(report.generationStatus, 'READY');
      await api.retryReport('j1');

      fake.response = {
        'state': 'ACTIVE',
        'publicUrl': 'https://x/r/tok',
        'pdfDownloadEnabled': true,
      };
      expect((await api.activateReportLink('j1')).state, 'ACTIVE');
      expect(
        (await api.revokeReportLink('j1', 'PRIVACY', 'note')).state,
        'ACTIVE',
      );
      expect((fake.last.body as Map)['reasonCode'], 'PRIVACY');
      expect(
        (await api.setPdfDownload('j1', false)).pdfDownloadEnabled,
        isTrue,
        reason: 'canned response passes through',
      );
      expect((fake.last.body as Map)['enabled'], isFalse);

      fake.bytesResponse = [37, 80, 68, 70];
      expect(await api.reportPdf('j1'), [37, 80, 68, 70]);
    });

    test('delivery read models and sends', () async {
      fake.response = [
        {'id': 'd1', 'channel': 'EMAIL', 'status': 'SENT', 'attempts': 1},
      ];
      expect((await api.deliveries('j1')).single.channel, 'EMAIL');

      fake.response = {
        'channels': [
          {'channel': ' email ', 'available': true},
          {'channel': 'SMS', 'available': false},
        ],
      };
      final channels = await api.deliveryChannels();
      expect(channels.map((c) => c.channel), ['EMAIL', 'SMS']);

      fake.response = {'channels': 'nope'};
      expect(await api.deliveryChannels(), isEmpty);
      fake.response = <String, dynamic>{};
      expect(
        await api.deliveryChannels(),
        isEmpty,
        reason: 'non-map payload yields empty',
      );

      fake.response = {'emailEnabled': true, 'emailRecipientCount': 2};
      final readiness = await api.deliveryReadiness(jobId: 'j1');
      expect(readiness.emailEnabled, isTrue);
      expect(fake.last.query, {'jobId': 'j1'});
      await api.deliveryReadiness();
      expect(fake.last.query, isEmpty);

      fake.response = [
        {
          'code': 'es',
          'nativeName': 'Español',
          'direction': 'ltr',
          'status': 'LIVE',
        },
        'junk',
      ];
      final languages = await api.i18nLanguages();
      expect(
        languages.single.code,
        'es',
        reason: 'non-map entries filtered out',
      );

      // L2-02: best-effort preference sync PUTs the existing /i18n/me.
      fake.response = <String, dynamic>{'language': 'es'};
      await api.setMeLanguage('es');
      expect(fake.last.method, 'PUT');
      expect(fake.last.path, contains('/i18n/me'));
      expect((fake.last.body as Map)['language'], 'es');

      fake.response = {'id': 'd9', 'channel': 'EMAIL', 'status': 'QUEUED'};
      final sent = await api.sendDelivery(
        'j1',
        channel: 'EMAIL',
        language: 'es',
        idempotencyKey: 'k-1',
      );
      expect(sent.id, 'd9');
      expect(fake.last.headers?['Idempotency-Key'], 'k-1');
      expect((fake.last.body as Map)['language'], 'es');

      final retried = await api.retryDelivery(
        'j1',
        'd9',
        idempotencyKey: 'k-2',
      );
      expect(retried.id, 'd9');
      expect(fake.last.headers?['Idempotency-Key'], 'k-2');
    });
  });

  group('clean job endpoints', () {
    test('list/detail/create/update and lifecycle actions', () async {
      fake.response = {
        'items': [cleanJobJson()],
        'page': 0,
        'size': 20,
        'total': 1,
        'totalPages': 1,
      };
      final page = await api.cleanJobs(status: 'DRAFT', search: ' toyota ');
      expect(page.items.single.id, 'j1');
      expect(fake.last.query, containsPair('search', 'toyota'));
      expect(fake.last.query, containsPair('status', 'DRAFT'));

      fake.response = cleanJobJson();
      expect((await api.cleanJob('j1')).reference, 'JOB-1');

      final created = await api.createCleanJob(
        const NewCleanJob(
          templateVersionId: 'tv1',
          customerName: 'Owner',
          customerPhone: '+971500000001',
          vehicleVin: '9BWZZZ377VT123456',
          vehicleMake: 'Toyota',
          vehicleModel: 'Yaris',
          vehicleYear: 2022,
          vehiclePlate: 'DXB-1',
          odometerValue: 10,
          odometerUnit: 'KM',
          transmission: 'AUTOMATIC',
          fuelType: 'PETROL',
          preferredLanguage: 'en',
          idempotencyKey: 'job-key-1',
        ),
      );
      expect(created.id, 'j1');
      expect(fake.last.headers?['Idempotency-Key'], 'job-key-1');
      expect((fake.last.body as Map)['customerName'], 'Owner');

      await api.updateCleanJob(
        'j1',
        const UpdateCleanJob(
          customerName: 'New Owner',
          customerPhone: '+971500000002',
          vehicleVin: '9BWZZZ377VT123457',
          vehicleMake: 'Nissan',
          vehicleModel: 'Patrol',
          vehicleYear: 2023,
          vehiclePlate: 'DXB-2',
          odometerValue: 20,
          odometerUnit: 'KM',
          transmission: 'AUTOMATIC',
          fuelType: 'PETROL',
          preferredLanguage: 'en',
          version: 3,
        ),
      );
      expect(fake.last.method, 'PUT');

      await api.assignCleanJob('j1', 'tech1', 'go', version: 3);
      expect((fake.last.body as Map)['technicianId'], 'tech1');
      await api.cancelCleanJob('j1', 'stop', version: 3);
      await api.updateJobConsent(
        'j1',
        consentGranted: false,
        version: 3,
        reason: 'withdrawn',
      );
      expect((fake.last.body as Map)['consentGranted'], isFalse);
      await api.rescheduleCleanJob('j1', '2030-01-01T09:00:00', 'move', 3, 60);
      expect(fake.last.path, contains('/reschedule'));
      await api.unassignCleanJob('j1', 'busy', 3);
      expect(fake.last.path, contains('/unassign'));
    });

    test(
      'review surface: assignments, submissions, review, checklist, history',
      () async {
        fake.response = [
          {'id': 'a1', 'technicianId': 'tech1', 'assignedBy': 'admin1'},
        ];
        expect((await api.jobAssignments('j1')).single.technicianId, 'tech1');

        fake.response = [
          {
            'revision': 2,
            'snapshotHash': 'abc',
            'submittedAt': '2026-01-01',
            'score': {'score': 80, 'grade': 'B'},
            'findings': <dynamic>[],
          },
        ];
        final submissions = await api.jobSubmissions('j1');
        expect(submissions.single.grade, 'B');
        expect(fake.last.path, contains('/submissions'));

        fake.response = {
          'jobId': 'j1',
          'status': 'PENDING_REVIEW',
          'itemsTotal': 3,
        };
        final review = await api.jobReview('j1');
        expect(review.itemsTotal, 3);

        fake.response = {
          'jobId': 'j1',
          'ready': true,
          'items': <dynamic>[],
          'itemsAssessed': 3,
          'itemsTotal': 3,
        };
        final checklist = await api.publishChecklist('j1');
        expect(checklist.ready, isTrue);

        fake.bytesResponse = [9, 9];
        expect(await api.reviewEvidenceBytes('j1', 'ev1'), [9, 9]);
        expect(fake.last.path, contains('/evidence/ev1/content'));
        expect(await api.jobSignatureBytes('j1'), [9, 9]);
        expect(fake.last.path, contains('/signature/content'));

        fake.response = [
          {'fromStatus': 'DRAFT', 'toStatus': 'ASSIGNED', 'actorName': 'Admin'},
        ];
        final history = await api.jobHistory('j1', page: 2);
        expect(history.single.toStatus, 'ASSIGNED');
        expect(fake.last.query, {'page': 2, 'size': 20});
      },
    );

    test('approve/reject/reopen/receipt/close bodies and paths', () async {
      fake.response = cleanJobJson();
      await api.approveJob(
        'j1',
        reason: 'ok',
        safetyCapReason: 'cap',
        version: 3,
      );
      expect(fake.last.headers?['Idempotency-Key'], 'approve:j1:3');
      expect((fake.last.body as Map)['safetyCapReason'], 'cap');

      await api.rejectJob(
        'j1',
        'needs work',
        version: 3,
        itemComments: {'BRK-01': '  fix it  ', 'TYRE-01': '   '},
      );
      final comments = (fake.last.body as Map)['itemComments'] as List;
      expect(comments.length, 1, reason: 'blank comments filtered out');
      expect((comments.single as Map)['comment'], 'fix it');
      expect(fake.last.path, contains('/reject'));

      await api.reopenJob('j1', 'redo', version: 4);
      expect(fake.last.path, contains('/reopen'));
      await api.recordJobReceipt('j1', 'received', 4);
      expect(fake.last.path, contains('/acknowledge'));
      await api.closeJob('j1', 'done', 4);
      expect(fake.last.path, contains('/close'));
    });

    test('publish idempotency reuses the in-flight key', () async {
      fake.response = {
        'jobId': 'j1',
        'status': 'ACTIVE',
        'publicUrl': 'https://x/r/tok',
        'pdfDownloadEnabled': true,
      };
      fake.gate = Completer<void>();
      final first = api.publishJob('j1');
      final second = api.publishJob('j1');
      await pumpEventQueue(times: 5);
      final inFlightKeys = fake.calls
          .map((c) => c.headers?['Idempotency-Key'])
          .toList();
      expect(inFlightKeys.length, 2);
      expect(
        inFlightKeys[0],
        inFlightKeys[1],
        reason: 'concurrent publishes share the retry key',
      );
      fake.gate!.complete();
      fake.gate = null;
      await Future.wait([first, second]);

      await api.publishJob('j1');
      final thirdKey = fake.calls.last.headers?['Idempotency-Key'];
      expect(
        thirdKey,
        isNot(inFlightKeys.first),
        reason: 'a completed publish releases its retry key',
      );
    });

    test('publish family, qr, documents and notifications', () async {
      fake.response = {
        'jobId': 'j1',
        'status': 'ACTIVE',
        'publicUrl': 'https://x/r/tok2',
        'pdfDownloadEnabled': false,
      };
      expect((await api.unpublishJob('j1', 'hide')).status, 'ACTIVE');
      expect((await api.rotateJobToken('j1')).publicUrl, contains('/r/'));
      expect((await api.revokeJob('j1', 'privacy')).status, 'ACTIVE');
      expect((await api.publicLink('j1')).jobId, 'j1');

      fake.bytesResponse = [137, 80, 78, 71];
      expect(await api.jobQr('j1'), [137, 80, 78, 71]);

      fake.response = [
        {
          'id': 'doc1',
          'documentTypeCode': 'INSPECTION_REPORT',
          'nameEn': 'Report',
          'language': 'en',
          'status': 'READY',
          'bytes': 42,
        },
        'junk',
      ];
      final docs = await api.jobDocuments('j1');
      expect(docs.single.bytes, 42);
      final retried = await api.retryJobDocument('j1', 'INSPECTION_REPORT');
      expect(retried.single.id, 'doc1');
      expect(fake.last.path, contains('INSPECTION_REPORT'));

      fake.response = [
        {'id': 'n1', 'type': 'JOB_ASSIGNED', 'payloadJson': '{}'},
      ];
      final inbox = await api.notifications(unreadOnly: true);
      expect(inbox.single.isRead, isFalse);
      expect(fake.last.query, {'unreadOnly': 'true'});
      fake.response = {
        'id': 'n1',
        'type': 'JOB_ASSIGNED',
        'readAt': '2026-01-02',
      };
      final read = await api.readNotification('n1');
      expect(read.isRead, isTrue);
    });

    test('counts and dashboard parse lenient payloads', () async {
      fake.response = {'draft': 2, 'total': 5};
      final counts = await api.cleanJobCounts();
      expect(counts.draft, 2);
      expect(counts.total, 5);
      expect(counts.cancelled, 0);

      fake.response = {
        'days': 7,
        'today': {'date': '2026-01-07', 'created': 1, 'published': 1},
        'trend': <dynamic>[],
      };
      final dashboard = await api.workshopDashboard(days: 7);
      expect(dashboard.days, 7);
      expect(dashboard.today.created, 1);
      expect(fake.last.path, contains('7'));
    });
  });
}
