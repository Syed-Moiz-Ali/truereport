import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_models.dart';
import 'package:platform_admin_app/src/platform_api.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';

/// FULLTEST S4 (platform): PlatformConfigApi and HttpPlatformAdminApi over
/// a recording fake ApiClient — endpoint paths, query/body construction
/// branches (empty filters omitted, trimming), idempotency headers on user
/// creation, the translation-update refetch branch, bytes export, and
/// null-list tolerance.
class _Call {
  _Call(this.method, this.path, {this.body, this.query, this.headers});
  final String method;
  final String path;
  final Object? body;
  final Map<String, dynamic>? query;
  final Map<String, String>? headers;
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient()
    : super(
        config: const ApiConfig(baseUrl: 'http://test', environment: 'test'),
      );

  final List<_Call> calls = [];
  Object? response = <String, dynamic>{};
  Object? Function(_Call)? handler;
  List<int> bytesResponse = [1, 2, 3];

  Object? _respond(_Call call) {
    calls.add(call);
    final h = handler;
    if (h != null) return h(call);
    return response;
  }

  _Call get last => calls.last;

  @override
  Future<dynamic> getDynamic(
    String path, {
    Map<String, dynamic>? query,
  }) async => _respond(_Call('GET', path, query: query));

  @override
  Future<dynamic> postDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async =>
      _respond(_Call('POST', path, body: body, query: query, headers: headers));

  @override
  Future<dynamic> putDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async =>
      _respond(_Call('PUT', path, body: body, query: query, headers: headers));

  @override
  Future<dynamic> patchDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async => _respond(
    _Call('PATCH', path, body: body, query: query, headers: headers),
  );

  @override
  Future<dynamic> deleteDynamic(
    String path, {
    Map<String, String>? headers,
  }) async => _respond(_Call('DELETE', path, headers: headers));

  @override
  Future<List<int>> getBytes(String path, {Map<String, dynamic>? query}) async {
    calls.add(_Call('GET', path, query: query));
    return bytesResponse;
  }
}

Map<String, dynamic> _m(Map<String, dynamic> value) => value;

void main() {
  late _FakeApiClient fake;
  late PlatformConfigApi api;

  setUp(() {
    fake = _FakeApiClient();
    api = PlatformConfigApi(fake, const ApiEndpoints(baseUrl: 'http://test'));
  });

  test('language registry endpoints parse lists and singles', () async {
    fake.response = <dynamic>[
      _m({
        'code': 'es',
        'nativeName': 'Español',
        'direction': 'ltr',
        'status': 'LIVE',
      }),
    ];
    final languages = await api.platformLanguages();
    expect(languages.single.code, 'es');
    expect(fake.last.method, 'GET');
    expect(fake.last.path, contains('platform/i18n/languages'));

    fake.response = <dynamic>[
      _m({'code': 'fr', 'name': 'French', 'direction': ''}),
    ];
    final catalog = await api.languageCatalog();
    expect(catalog.single.direction, 'ltr', reason: 'empty direction defaults');

    fake.response = <dynamic>[
      _m({'app': 'technician', 'translated': 3, 'total': 5}),
    ];
    expect((await api.appCoverage('es')).single.missing, 2);

    fake.response = _m({
      'code': 'zz',
      'nativeName': 'Zed',
      'direction': 'ltr',
      'status': 'DRAFT',
    });
    final created = await api.createLanguage(
      code: 'zz',
      nativeName: 'Zed',
      direction: 'ltr',
    );
    expect(created.isInSetup, isTrue);
    expect(fake.last.method, 'POST');
    expect((fake.last.body as Map)['code'], 'zz');

    expect((await api.retireLanguage('zz')).code, 'zz');
    expect(fake.last.method, 'DELETE');

    fake.response = <dynamic>[
      _m({'code': 'es'}),
    ];
    expect((await api.contentLanguages()).single.code, 'es');
    expect((await api.i18nLanguages()).single.code, 'es');

    fake.response = _m({
      'language': 'ar',
      'direction': 'rtl',
      'fallback': 'en',
    });
    expect((await api.meLanguage()).direction, 'rtl');
    expect((await api.setMeLanguage('es')).language, 'ar');
    expect((fake.last.body as Map)['language'], 'es');

    fake.response = _m({
      'languages': ['es'],
      'namespaces': {
        'common': {'total': 2, 'missing': <dynamic>[]},
      },
    });
    expect((await api.translationCoverage()).languages, ['es']);

    fake.response = _m({'language': 'es', 'readinessPercent': 50});
    final readiness = await api.readiness('es');
    expect(readiness.language, 'es');
    expect(fake.last.path, contains('es'));
  });

  test('content review queue query and action branches', () async {
    fake.response = <dynamic>[
      _m({
        'entityType': 'ITEM',
        'entityId': 'i1',
        'field': 'label',
        'lang': 'es',
        'body': 'Freno',
        'origin': 'MACHINE',
        'status': 'PENDING_REVIEW',
      }),
      'junk',
    ];
    final items = await api.contentReview(
      lang: 'es',
      entityType: 'ITEM',
      page: 1,
      size: 10,
    );
    expect(items.single.body, 'Freno', reason: 'non-map rows filtered');
    expect(fake.last.query, {
      'lang': 'es',
      'entityType': 'ITEM',
      'page': '1',
      'size': '10',
    });

    await api.contentReview(lang: 'es', state: 'STALE');
    expect(fake.last.query, containsPair('state', 'STALE'));

    fake.response = _m({
      'lang': 'es',
      'states': {'REVIEWED': 2},
      'targets': 2,
    });
    final summary = await api.contentReviewSummary('es', entityType: 'ITEM');
    expect(summary.covered, 2);
    expect(fake.last.query, {'lang': 'es', 'entityType': 'ITEM'});

    fake.response = <dynamic>[
      _m({
        'entityType': 'ITEM',
        'entityId': 'i1',
        'field': 'label',
        'error': 'boom',
      }),
    ];
    expect((await api.contentFailedJobs(lang: 'es')).single.error, 'boom');

    fake.response = _m({'retried': 3});
    expect(await api.retryFailedJobs(lang: 'es'), 3);
    expect((fake.last.body as Map), {'lang': 'es'});

    fake.response = _m({'retried': 'many'});
    expect(
      await api.retryFailedJobs(lang: 'es', entityType: 'ITEM'),
      0,
      reason: 'non-numeric retried counts as zero',
    );
    expect((fake.last.body as Map)['entityType'], 'ITEM');
  });

  test('bulk approve, selected approve, backfill and review bodies', () async {
    fake.response = _m({'approved': 4, 'lang': 'es', 'dryRun': true});
    final dry = await api.bulkApproveContent(
      lang: 'es',
      dryRun: true,
      entityTypes: ['ITEM'],
    );
    expect(dry.dryRun, isTrue);
    expect((fake.last.body as Map), {
      'lang': 'es',
      'dryRun': true,
      'entityTypes': ['ITEM'],
    });

    await api.bulkApproveContent(lang: 'es');
    expect((fake.last.body as Map).containsKey('entityTypes'), isFalse);

    const selected = TranslationReviewItem(
      entityType: 'ITEM',
      entityId: 'i1',
      field: 'label',
      lang: 'es',
      body: 'Freno',
      origin: 'MACHINE',
      status: 'PENDING_REVIEW',
      provider: 'fake',
      sourceText: 'Brake',
      safetyCritical: false,
      reviewNote: '',
    );
    fake.response = _m({'approved': 1, 'lang': 'es'});
    await api.approveSelectedContent(lang: 'es', items: [selected]);
    final body = fake.last.body as Map;
    expect((body['items'] as List).single, {
      'entityType': 'ITEM',
      'entityId': 'i1',
      'field': 'label',
    });

    fake.response = _m({'enqueued': 9, 'skipped': 1});
    final backfill = await api.backfillContent(lang: 'fr');
    expect(backfill.enqueued, 9);
    expect((fake.last.body as Map), {
      'languages': ['fr'],
      'dryRun': false,
    });

    fake.response = _m({
      'entityType': 'ITEM',
      'entityId': 'i1',
      'field': 'label',
      'body': 'Nuevo',
    });
    final reviewed = await api.reviewContent(
      entityType: 'ITEM',
      entityId: 'i1',
      field: 'label',
      lang: 'es',
      action: 'EDIT',
      body: 'Nuevo',
    );
    expect(reviewed.body, 'Nuevo');
    expect(fake.last.query, {'lang': 'es'});
    expect((fake.last.body as Map), {'action': 'EDIT', 'body': 'Nuevo'});

    await api.reviewContent(
      entityType: 'ITEM',
      entityId: 'i1',
      field: 'label',
      lang: 'es',
      action: 'APPROVE',
    );
    expect((fake.last.body as Map), {
      'action': 'APPROVE',
    }, reason: 'null body/note omitted');
  });

  test('manual translation units endpoints', () async {
    fake.response = _m({
      'lang': 'es',
      'total': 1,
      'page': 0,
      'size': 50,
      'items': [
        _m({
          'entityType': 'ITEM',
          'entityId': 'i1',
          'field': 'label',
          'sourceText': 'Brake',
        }),
      ],
    });
    final page = await api.contentUnits(
      lang: 'es',
      filter: 'missing',
      query: '  brake ',
    );
    expect(page.items.single.entityId, 'i1');
    expect(fake.last.query, {
      'lang': 'es',
      'filter': 'missing',
      'query': 'brake',
      'page': '0',
      'size': '50',
    });

    fake.response = _m({
      'entityType': 'ITEM',
      'entityId': 'i1',
      'field': 'label',
      'body': 'Freno',
    });
    final written = await api.writeContentTranslation(
      entityType: 'ITEM',
      entityId: 'i1',
      field: 'label',
      lang: 'es',
      text: '  Freno  ',
    );
    expect(written.text, 'Freno');
    expect((fake.last.body as Map), {'body': 'Freno'}, reason: 'text trimmed');
    expect(fake.last.method, 'PUT');

    final generated = await api.generateContentTranslation(
      entityType: 'ITEM',
      entityId: 'i1',
      field: 'label',
      lang: 'es',
    );
    expect(generated.text, 'Freno');
    expect(fake.last.method, 'POST');
    expect(fake.last.body, <String, dynamic>{});
  });

  test('categories and items endpoints incl. query trimming', () async {
    fake.response = <dynamic>[
      _m({'id': 'c1', 'code': 'BRK', 'nameEn': 'Brakes'}),
    ];
    expect((await api.categories()).single.code, 'BRK');

    fake.response = _m({'id': 'c1', 'code': 'BRK', 'nameEn': 'Brakes'});
    expect((await api.createCategory({'code': 'BRK'})).code, 'BRK');
    expect((await api.updateCategory('c1', {'name': 'Brakes'})).code, 'BRK');
    expect(fake.last.method, 'PUT');
    expect((await api.retireCategory('c1')).code, 'BRK');
    await api.reorderCategories(['c2', 'c1']);
    expect((fake.last.body as Map)['orderedIds'], ['c2', 'c1']);

    fake.response = <dynamic>[
      _m({'id': 'i1', 'code': 'BRK-01', 'labelEn': 'Brake'}),
    ];
    final items = await api.items(
      search: '  toyota ',
      categoryId: '',
      status: 'DRAFT',
    );
    expect(items.single.code, 'BRK-01');
    expect(fake.last.query, {'search': 'toyota', 'status': 'DRAFT'});

    await api.items(categoryId: 'c1');
    expect(fake.last.query, {'categoryId': 'c1'});

    fake.response = _m({
      'item': _m({'id': 'i1', 'code': 'BRK-01'}),
      'versions': <dynamic>[],
    });
    expect((await api.itemDetail('i1')).item.code, 'BRK-01');
    expect((await api.createItem({'code': 'X'})).item.id, 'i1');
    expect((await api.createItemDraft('i1')).versions, isEmpty);
    expect((await api.createItemVersion('i1')).item.id, 'i1');
    fake.response = _m({'id': 'i1', 'code': 'BRK-01'});
    expect((await api.retireItem('i1')).code, 'BRK-01');
    await api.reorderItems(['i2', 'i1']);
    expect((fake.last.body as Map)['orderedIds'], ['i2', 'i1']);
  });

  test('updateTranslation parses inline detail or refetches', () async {
    fake.response = _m({
      'item': _m({'id': 'i1', 'code': 'BRK-01'}),
      'versions': <dynamic>[],
    });
    final inline = await api.updateTranslation(
      'i1',
      'v1',
      'es',
      label: 'Freno',
      instruction: 'P',
    );
    expect(inline.item.code, 'BRK-01');
    expect(fake.calls.length, 1, reason: 'inline detail needs no refetch');
    expect(fake.last.method, 'PUT');

    fake.handler = (call) {
      if (call.method == 'PUT') return _m({'id': 'v1'});
      return _m({
        'item': _m({'id': 'i1', 'code': 'REFETCHED'}),
        'versions': <dynamic>[],
      });
    };
    final refetched = await api.updateTranslation(
      'i1',
      'v1',
      'es',
      label: 'Freno',
      instruction: 'P',
    );
    expect(refetched.item.code, 'REFETCHED');
    expect(fake.calls.length, 3, reason: 'PUT then GET detail');
    expect(fake.last.method, 'GET');
    fake.handler = null;
  });

  test('item metadata and config replace endpoints', () async {
    fake.response = _m({'itemId': 'i1', 'measurementUnit': 'mm'});
    expect((await api.itemMetadata('i1')).measurementUnit, 'mm');

    const metadata = ItemMetadata(
      itemId: 'i1',
      measurementUnit: 'mm',
      sensorTool: 'gauge',
      safetyCritical: true,
      multiPoint: false,
      maxTyreAgeYears: null,
      allowFreeTextNote: true,
      sortOrder: 1,
      guideImageId: ' img ',
    );
    fake.response = _m({'itemId': 'i1', 'measurementUnit': 'cm'});
    expect(
      (await api.updateItemMetadata('i1', metadata)).measurementUnit,
      'cm',
    );
    expect((fake.last.body as Map)['guideImageId'], 'img');

    fake.response = _m({
      'metadata': _m({'itemId': 'i1'}),
    });
    final config = await api.itemConfig('i1', 'v1');
    expect(config.metadata.itemId, 'i1');
    expect(config.evidenceRules, isEmpty);

    fake.response = <dynamic>[
      _m({'resultCode': 'DEFECT_FOUND', 'minPhotos': 2}),
    ];
    final rules = await api.replaceEvidenceRules('i1', 'v1', [
      EvidenceRule.fromJson({'resultCode': 'DEFECT_FOUND', 'minPhotos': 2}),
    ]);
    expect(rules.single.minPhotos, 2);
    expect(
      ((fake.last.body as Map)['rules'] as List).single['resultCode'],
      'DEFECT_FOUND',
    );

    fake.response = <dynamic>[
      _m({'fieldCode': 'SEVERITY'}),
    ];
    final fields = await api.replaceIssueFields('i1', 'v1', [
      IssueField.fromJson({'fieldCode': 'SEVERITY'}),
    ]);
    expect(fields.single.fieldCode, 'SEVERITY');

    fake.response = <dynamic>[
      _m({'fieldCode': 'MEASUREMENT', 'maxValue': 3}),
    ];
    final bands = await api.replaceMeasurementBands('i1', 'v1', [
      MeasurementBand.fromJson({'fieldCode': 'MEASUREMENT', 'maxValue': 3}),
    ]);
    expect(bands.single.maxValue, 3);

    fake.response = _m({'id': 'v1', 'versionNo': 2, 'status': 'PUBLISHED'});
    expect((await api.publishItemVersion('i1', 'v1')).status, 'PUBLISHED');
  });

  test('master templates lifecycle and body branches', () async {
    fake.response = <dynamic>[
      _m({'id': 't1', 'code': 'STD', 'name': 'Standard'}),
    ];
    final templates = await api.masterTemplates(
      publishedOnly: true,
      status: 'ACTIVE',
    );
    expect(templates.single.code, 'STD');
    expect(fake.last.query, {'publishedOnly': 'true', 'status': 'ACTIVE'});

    await api.masterTemplates();
    expect(fake.last.query, <String, dynamic>{});

    fake.response = _m({
      'id': 't1',
      'code': 'STD',
      'versions': <dynamic>[],
      'categories': <dynamic>[],
    });
    expect((await api.masterTemplate('t1')).code, 'STD');

    fake.response = _m({'id': 'v1', 'templateId': 't1', 'status': 'DRAFT'});
    expect((await api.masterTemplateVersion('t1', 'v1')).isDraft, isTrue);
    expect(
      (await api.replaceMasterTemplateCategories('t1', 'v1', [
        {'categoryId': 'c1'},
      ])).templateId,
      't1',
    );
    expect((fake.last.body as Map)['categories'], [
      {'categoryId': 'c1'},
    ]);
    expect(
      (await api.replaceMasterTemplateItems('t1', 'v1', [
        {'itemId': 'i1'},
      ])).id,
      'v1',
    );

    fake.response = _m({'id': 't1', 'code': 'STD'});
    final created = await api.createMasterTemplate(
      code: 'STD',
      name: 'Standard',
      description: '  Desc ',
    );
    expect(created.code, 'STD');
    expect((fake.last.body as Map)['description'], 'Desc');

    await api.createMasterTemplate(
      code: 'STD',
      name: 'Standard',
      description: '   ',
    );
    expect((fake.last.body as Map).containsKey('description'), isFalse);

    await api.updateMasterTemplate('t1', name: 'Renamed');
    expect((fake.last.body as Map), {'name': 'Renamed', 'description': ''});

    expect((await api.createMasterTemplateDraft('t1')).id, 't1');
    expect((await api.publishMasterTemplate('t1', 'v1')).id, 't1');
    expect((await api.approveMasterTemplate('t1', 'v1')).id, 't1');
    expect(
      (await api.rejectMasterTemplate('t1', 'v1', reason: '  needs work ')).id,
      't1',
    );
    expect((fake.last.body as Map), {'reason': 'needs work'});

    await api.rejectMasterTemplate('t1', 'v1');
    expect(fake.last.body, <String, dynamic>{});
    expect((await api.retireMasterTemplate('t1')).id, 't1');
  });

  test('option sets and document types endpoints', () async {
    fake.response = <dynamic>[
      _m({'id': 's1', 'code': 'SEVERITY'}),
    ];
    expect((await api.optionSets()).single.code, 'SEVERITY');

    fake.response = _m({'id': 's1', 'code': 'SEVERITY'});
    expect((await api.createOptionSet({'code': 'SEVERITY'})).code, 'SEVERITY');
    expect(
      (await api.updateOptionSet('s1', {'name': 'Severity'})).code,
      'SEVERITY',
    );
    expect((await api.retireOptionSet('s1')).code, 'SEVERITY');

    fake.response = <dynamic>[
      _m({'id': 'v1', 'code': 'MINOR'}),
    ];
    expect((await api.optionSetValues('s1')).single.code, 'MINOR');

    fake.response = _m({'id': 'v1', 'code': 'MINOR'});
    expect((await api.addOptionValue('s1', {'code': 'MINOR'})).code, 'MINOR');
    expect(
      (await api.updateOptionValue('s1', 'v1', {'code': 'MINOR'})).code,
      'MINOR',
    );
    expect(
      (await api.retireOptionValue('s1', 'v1', replacementCode: 'MAJOR')).code,
      'MINOR',
    );
    expect((fake.last.body as Map), {'replacementCode': 'MAJOR'});
    await api.retireOptionValue('s1', 'v1');
    expect(fake.last.body, <String, dynamic>{});

    fake.response = <dynamic>[
      _m({'id': 'v1', 'code': 'MINOR'}),
    ];
    expect(
      (await api.reorderOptionValues('s1', ['MINOR'])).single.code,
      'MINOR',
    );
    expect((fake.last.body as Map)['orderedCodes'], ['MINOR']);

    fake.response = <dynamic>[
      _m({'id': 'd1', 'code': 'INVOICE'}),
    ];
    expect((await api.documentTypes()).single.code, 'INVOICE');

    fake.response = _m({'id': 'd1', 'code': 'INVOICE'});
    expect((await api.createDocumentType({'code': 'INVOICE'})).code, 'INVOICE');
    expect(
      (await api.updateDocumentType('d1', {'code': 'INVOICE'})).code,
      'INVOICE',
    );
    expect((await api.retireDocumentType('d1')).code, 'INVOICE');
    await api.reorderDocumentTypes(['d2', 'd1']);
    expect((fake.last.body as Map)['orderedIds'], ['d2', 'd1']);
  });

  test('governance, releases and audit endpoints', () async {
    fake.response = _m({'created': 2, 'skipped': 1, 'errors': <dynamic>[]});
    expect((await api.seedDefaultChecklist()).created, 2);

    fake.response = _m({'healthy': true, 'checks': <dynamic>[]});
    expect((await api.configHealth()).healthy, isTrue);
    expect((await api.configHealthFor('ITEM')).healthy, isTrue);

    fake.response = _m({
      'entityType': 'ITEM',
      'entityId': 'i1',
      'blocked': true,
    });
    expect((await api.impact('ITEM', 'i1')).blocked, isTrue);

    fake.response = <dynamic>[
      _m({'id': 'r1', 'status': 'DRAFT'}),
    ];
    expect((await api.releases()).single.id, 'r1');

    fake.response = _m({'id': 'r1', 'status': 'DRAFT'});
    expect((await api.createRelease({'entityType': 'ITEM'})).id, 'r1');
    expect((await api.transitionRelease('r1', 'publish')).id, 'r1');
    expect(fake.last.path, contains('publish'));

    fake.response = <dynamic>[
      _m({'id': 'a1', 'action': 'CREATE'}),
    ];
    expect((await api.auditEvents()).single.action, 'CREATE');

    fake.response = _m({
      'items': <dynamic>[],
      'total': 0,
      'page': 0,
      'size': 25,
    });
    final page = await api.auditEventsPage(action: 'CREATE', search: 'item');
    expect(page.size, 25);
    expect(fake.last.query, {
      'action': 'CREATE',
      'search': 'item',
      'sort': 'occurredAt,desc',
      'page': 0,
      'size': 25,
    });

    await api.auditEventsPage();
    expect(fake.last.query, {'sort': 'occurredAt,desc', 'page': 0, 'size': 25});

    fake.bytesResponse = [65, 66];
    final bytes = await api.exportAuditEvents(format: 'csv', action: 'CREATE');
    expect(bytes, [65, 66]);
    expect(fake.last.path, contains('audit-events/export'));
    expect(fake.last.query, {
      'format': 'csv',
      'action': 'CREATE',
      'sort': 'occurredAt,desc',
    });
  });

  test('overview, dashboard and equipment endpoints', () async {
    fake.response = _m({
      'workshops': _m({'total': 2, 'active': 1}),
    });
    final overview = await api.overview();
    expect(overview.workshops.total, 2);
    expect(fake.last.path, contains('platform/overview'));

    fake.response = _m({'days': 14});
    final dashboard = await api.dashboard();
    expect(dashboard.days, 14);
    expect(fake.last.path, contains('platform/dashboard?days=14'));

    fake.response = <dynamic>[
      _m({'id': 'e1', 'code': 'LIFT'}),
    ];
    expect((await api.equipment()).single.code, 'LIFT');

    fake.response = 'not-a-map';
    final tolerant = await api.overview();
    expect(
      tolerant.isEmpty,
      isTrue,
      reason: 'non-map payload collapses via _map',
    );
  });

  test('HttpPlatformAdminApi hierarchy and user administration', () async {
    final adminApi = HttpPlatformAdminApi(
      fake,
      const ApiEndpoints(baseUrl: 'http://test'),
    );

    fake.response = _m({
      'workshops': <dynamic>[],
      'totalWorkshops': 0,
      'totalAccounts': 0,
    });
    final hierarchy = await adminApi.hierarchy(search: '  alpha ', status: ' ');
    expect(hierarchy.totalWorkshops, 0);
    expect(fake.last.query, {'search': 'alpha'});

    fake.response = _m({'id': 'w1', 'name': 'Alpha'});
    expect((await adminApi.workshopDetail('w1')).name, 'Alpha');

    fake.response = _m({'userId': 'u1', 'email': 't@x.test'});
    final createdUser = await adminApi.createUser(
      email: 't@x.test',
      displayName: 'Tech',
      temporaryPassword: 'secret123',
      role: 'TECHNICIAN',
      workshopId: 'w1',
    );
    expect(createdUser.userId, 'u1');
    var body = fake.last.body as Map;
    expect(
      body.containsKey('bayAssignment'),
      isFalse,
      reason: 'null optionals omitted',
    );
    expect(fake.last.headers?['Idempotency-Key'], isNotEmpty);

    await adminApi.createUser(
      email: 't@x.test',
      displayName: 'Tech',
      temporaryPassword: 'secret123',
      role: 'TECHNICIAN',
      workshopId: 'w1',
      bayAssignment: 'BAY-1',
      certifications: 'EV',
    );
    body = fake.last.body as Map;
    expect(body['bayAssignment'], 'BAY-1');
    expect(body['certifications'], 'EV');

    fake.response = null;
    expect(
      await adminApi.platformAdmins(),
      isEmpty,
      reason: 'null list tolerated',
    );

    fake.response = <dynamic>[
      _m({'userId': 'a1', 'role': 'PLATFORM_ADMIN'}),
    ];
    expect((await adminApi.platformAdmins()).single.userId, 'a1');

    fake.response = _m({'userId': 'a2'});
    expect(
      (await adminApi.createPlatformAdmin(
        email: 'b@x.test',
        displayName: 'Second',
        temporaryPassword: 'secret123',
      )).userId,
      'a2',
    );
    expect(fake.last.headers?['Idempotency-Key'], isNotEmpty);

    expect((await adminApi.disablePlatformAdmin('a2', 'left')).userId, 'a2');
    expect(fake.last.method, 'PATCH');
    expect((fake.last.body as Map)['reason'], 'left');

    fake.response = _m({
      'id': 'w2',
      'name': 'Beta',
      'contactEmail': 'b@x.test',
    });
    expect(
      (await adminApi.registerWorkshop(
        name: 'Beta',
        contactEmail: 'b@x.test',
        timezone: 'Europe/Berlin',
      )).id,
      'w2',
    );
    expect(fake.last.headers?['Idempotency-Key'], isNotEmpty);
    expect((fake.last.body as Map)['timezone'], 'Europe/Berlin');

    fake.response = <String>['Asia/Dubai', 'Europe/Berlin'];
    expect(await adminApi.timezones(), ['Asia/Dubai', 'Europe/Berlin']);
    expect(fake.last.method, 'GET');

    fake.response = _m({'userId': 'u1', 'status': 'DISABLED'});
    expect((await adminApi.disableUser('u1', 'audit')).status, 'DISABLED');
    fake.response = _m({'userId': 'u1', 'status': 'ACTIVE'});
    expect((await adminApi.reactivateUser('u1', 'back')).status, 'ACTIVE');
    expect(
      (await adminApi.resetUserPassword('u1', 'new-secret-1')).userId,
      'u1',
    );
    expect(fake.last.headers?['Idempotency-Key'], isNotEmpty);
    expect((fake.last.body as Map)['newPassword'], 'new-secret-1');

    fake.response = _m({'id': 'w1', 'name': 'Renamed'});
    expect(
      (await adminApi.updateWorkshop('w1', name: 'Renamed')).name,
      'Renamed',
    );
    expect(fake.last.body, {
      'name': 'Renamed',
    }, reason: 'unspecified fields omitted');

    fake.response = _m({'id': 'w1', 'name': 'Alpha', 'status': 'DISABLED'});
    expect(
      (await adminApi.deactivateWorkshop('w1', 'closed')).status,
      'DISABLED',
    );
    fake.response = _m({'id': 'w1', 'name': 'Alpha', 'status': 'ACTIVE'});
    expect(
      (await adminApi.reactivateWorkshop('w1', 'reopened')).status,
      'ACTIVE',
    );
  });
}
