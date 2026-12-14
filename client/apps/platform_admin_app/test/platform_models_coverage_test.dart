import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/languages/manual_translation_models.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_models.dart';
import 'package:platform_admin_app/src/platform_catalogue_models.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_dashboard_models.dart';
import 'package:platform_admin_app/src/platform_models.dart';

/// FULLTEST S4 (platform): defensive parsing of every config/dashboard/
/// catalogue model — scalar coercion variants, legacy-field fallbacks,
/// translation-map resolution, count-map shapes, and derived getters.
void main() {
  group('category and item legacy fallbacks', () {
    test('category code falls back to slug and name chain resolves', () {
      final bySlug = PlatformCategory.fromJson({
        'id': 'c1',
        'slug': 'BRK',
        'nameEn': 'Brakes',
        'status': 'ACTIVE',
        'sortOrder': '2',
        'itemCount': 3.0,
      });
      expect(bySlug.code, 'BRK');
      expect(bySlug.nameEn, 'Brakes');
      expect(bySlug.labelEn, 'Brakes');
      expect(bySlug.active, isTrue, reason: 'active derived from status');
      expect(bySlug.displayName, 'Brakes');
      expect(bySlug.toRequestJson()['name'], 'Brakes');

      final byLabel = PlatformCategory.fromJson({
        'code': 'TYR',
        'labelEn': 'Tyres',
        'status': 'RETIRED',
        'translations': {
          'name': {'es': 'Neumáticos', 'ar': '  '},
          'other': 'not-a-map',
          'empty': {'fr': null},
        },
      });
      expect(byLabel.active, isFalse);
      expect(byLabel.nameFor('es'), 'Neumáticos');
      expect(
        byLabel.nameFor('ar'),
        'Tyres',
        reason: 'blank overlay falls back',
      );
      expect(byLabel.translations.containsKey('other'), isFalse);
      expect(byLabel.translations.containsKey('empty'), isFalse);

      const bare = PlatformCategory(
        id: 'x',
        code: 'MISC',
        status: '',
        sortOrder: 0,
        active: false,
        itemCount: 0,
      );
      expect(bare.displayName, 'MISC', reason: 'empty name falls back to code');
    });

    test('translation map ignores non-string field keys and nulls', () {
      final item = PlatformItem.fromJson({
        'id': 'i1',
        'code': 'BRK-01',
        'labelEn': 'Brake',
        'translations': {
          7: {'es': 'ignored'},
          'label': {'es': 'Freno', 'fr': null},
        },
      });
      expect(item.labelFor('es'), 'Freno');
      expect(item.labelFor('de'), 'Brake');
      expect(item.translations.keys, ['label']);
    });

    test('platform item stableCode/name/version fallbacks', () {
      final legacy = PlatformItem.fromJson({
        'id': 'i1',
        'code': 'OLD-1',
        'labelEn': 'Legacy label',
        'instructionEn': 'Legacy instruction',
        'standardSpecEn': 'Min 3mm',
        'currentVersion': '4',
        'maxTyreAgeYears': 8.0,
        'safetyCritical': true,
      });
      expect(legacy.code, 'OLD-1');
      expect(legacy.label, 'Legacy label');
      expect(legacy.instructionEn, 'Legacy instruction');
      expect(legacy.standardSpecEn, 'Min 3mm');
      expect(legacy.currentVersion, 4);
      expect(legacy.maxTyreAgeYears, 8);
      expect(legacy.safetyCritical, isTrue);

      final current = PlatformItem.fromJson({
        'stableCode': 'NEW-1',
        'code': 'OLD-1',
        'label': 'Current',
      });
      expect(current.code, 'NEW-1');
      expect(current.labelEn, 'Current');
      expect(current.currentVersion, isNull);
      expect(current.sampleData, isFalse);
    });

    test('item version field-keyed and legacy locale-keyed translations', () {
      final fieldKeyed = PlatformItemVersion.fromJson({
        'id': 'v1',
        'versionNo': '2',
        'status': 'DRAFT',
        'resultOptions': ['PASS', 42],
        'labelEn': 'Brake',
        'translations': {
          'label': {'es': 'Freno'},
          'instruction': {'es': 'Presione'},
        },
      });
      expect(fieldKeyed.versionNo, 2);
      expect(fieldKeyed.resultOptions, ['PASS', '42']);
      expect(fieldKeyed.labelFor('es'), 'Freno');
      expect(fieldKeyed.instructionFor('es'), 'Presione');
      expect(fieldKeyed.standardSpecFor('es'), '');
      expect(fieldKeyed.translations['es']?.label, 'Freno');

      final legacyKeyed = PlatformItemVersion.fromJson({
        'label': 'Source label',
        'translations': {
          'es': {'label': 'Freno', 'instruction': 'Presione'},
          'broken': 'junk',
        },
      });
      expect(legacyKeyed.labelEn, 'Source label');
      expect(legacyKeyed.labelFor('es'), 'Freno');
      expect(legacyKeyed.translations.keys, ['es']);
    });

    test('item detail draft and published resolution', () {
      final detail = PlatformItemDetail.fromJson({
        'item': {'id': 'i1', 'code': 'X'},
        'versions': [
          {'id': 'v1', 'status': 'ARCHIVED'},
          {'id': 'v2', 'status': 'DRAFT'},
          {'id': 'v3', 'status': 'PUBLISHED'},
        ],
      });
      expect(detail.draftVersion?.id, 'v2');
      expect(detail.publishedVersion?.id, 'v3');

      final noPublished = PlatformItemDetail.fromJson({
        'item': {'id': 'i1'},
        'versions': [
          {'id': 'v9', 'status': 'ARCHIVED'},
        ],
      });
      expect(
        noPublished.publishedVersion?.id,
        'v9',
        reason: 'falls back to first',
      );
      expect(noPublished.draftVersion, isNull);

      final empty = PlatformItemDetail.fromJson({
        'item': {'id': 'i1'},
      });
      expect(empty.publishedVersion, isNull);
    });
  });

  group('item config pieces', () {
    test('metadata standardSpec chain and toJson guide image', () {
      final legacy = ItemMetadata.fromJson({
        'itemId': 'i1',
        'standardSpecEn': 'Legacy spec',
        'maxTyreAgeYears': '6',
        'guideImageId': '  img-1 ',
      });
      expect(legacy.standardSpecEn, 'Legacy spec');
      expect(legacy.maxTyreAgeYears, 6);
      expect(legacy.toJson()['guideImageId'], 'img-1 trimmed'.split(' ').first);

      final current = ItemMetadata.fromJson({
        'standardSpec': 'Current spec',
        'standardSpecEn': 'Legacy spec',
        'guideImageId': '   ',
      });
      expect(current.standardSpecEn, 'Current spec');
      expect(current.toJson()['guideImageId'], isNull);
      expect(evidenceDurationSeconds(' 12 '), 12);
      expect(evidenceDurationSeconds(''), isNull);
      expect(evidenceDurationSeconds('-3'), isNull);
      expect(evidenceDurationSeconds('1.5'), isNull);
      expect(evidenceDurationsInvalid('5', '5'), isTrue);
      expect(evidenceDurationsInvalid('5', '9'), isFalse);
      expect(evidenceDurationsInvalid('', ''), isFalse);
      expect(evidenceDurationsInvalid('abc', '9'), isTrue);
      expect(
        evidenceDurationsInvalid('0', '9'),
        isTrue,
        reason: 'zero is not positive',
      );
    });

    test('evidence rule, measurement band and issue field payloads', () {
      final rule = EvidenceRule.fromJson({
        'resultCode': 'DEFECT_FOUND',
        'minPhotos': '2',
        'minDurationSeconds': '5',
      });
      expect(rule.minPhotos, 2);
      expect(rule.minDurationSeconds, 5);
      expect(rule.maxDurationSeconds, isNull);
      expect(rule.toJson()['requiredEvidenceType'], isNull);

      const typedRule = EvidenceRule(
        resultCode: 'X',
        minPhotos: 1,
        minVideos: 0,
        minNotesChars: 0,
        requiredEvidenceType: 'PHOTO',
      );
      expect(typedRule.toJson()['requiredEvidenceType'], 'PHOTO');

      final band = MeasurementBand.fromJson({
        'fieldCode': 'MEASUREMENT',
        'minValue': '1.5',
        'maxValue': 3,
        'labelEn': 'Worn',
        'translations': {
          'label': {'es': 'Desgastado'},
        },
      });
      expect(band.minValue, 1.5);
      expect(band.labelEn, 'Worn');
      expect(band.labelFor('es'), 'Desgastado');
      expect(band.labelFor('en'), 'Worn');
      expect(band.toJson()['label'], 'Worn');

      final field = IssueField.fromJson({
        'id': 9,
        'fieldCode': 'SEVERITY',
        'labelEn': 'Severity',
        'required': true,
        'minValue': '1.5',
        'allowedValues': ['MINOR', 2],
      });
      expect(field.id, '9');
      expect(field.minValue, 1.5);
      expect(field.maxValue, isNull);
      expect(field.allowedValues, ['MINOR', '2']);
      expect(field.labelFor('ar'), 'Severity');

      final emptyField = IssueField.fromJson({'fieldCode': 'X'});
      expect(emptyField.id, isNull);
      expect(emptyField.toJson()['optionSetCode'], isNull);
      expect(emptyField.toJson()['dependsOnFieldCode'], isNull);
    });

    test('item config aggregates lists and tolerates absence', () {
      final config = ItemConfig.fromJson({
        'metadata': {'itemId': 'i1'},
        'evidenceRules': [
          {'resultCode': 'X'},
        ],
        'issueFields': [
          {'fieldCode': 'SEVERITY'},
        ],
        'measurementBands': [
          {'fieldCode': 'MEASUREMENT'},
        ],
      });
      expect(config.evidenceRules.single.resultCode, 'X');
      expect(config.issueFields.single.fieldCode, 'SEVERITY');
      expect(config.measurementBands.single.fieldCode, 'MEASUREMENT');

      final bare = ItemConfig.fromJson({});
      expect(bare.metadata.itemId, '');
      expect(bare.evidenceRules, isEmpty);
    });
  });

  group('option sets and document types', () {
    test('option value metadata tone/icon fallbacks', () {
      final fromMetadata = OptionValue.fromJson({
        'id': 'v1',
        'code': 'MAJOR',
        'labelEn': 'Major',
        'labelKey': ' option.major ',
        'metadataJson': '{"tone":"danger","icon":"alert"}',
      });
      expect(fromMetadata.labelEn, 'Major');
      expect(fromMetadata.labelKey, 'option.major');
      expect(fromMetadata.tone, 'danger');
      expect(fromMetadata.icon, 'alert');

      final explicit = OptionValue.fromJson({
        'code': 'MINOR',
        'tone': 'ok',
        'metadataJson': '{"tone":"danger"}',
      });
      expect(explicit.tone, 'ok', reason: 'explicit tone wins over metadata');

      final broken = OptionValue.fromJson({
        'code': 'X',
        'metadataJson': 'not json',
      });
      expect(broken.tone, '');
      final emptyMeta = OptionValue.fromJson({
        'code': 'X',
        'metadataJson': '{}',
      });
      expect(emptyMeta.icon, '');
      final listMeta = OptionValue.fromJson({
        'code': 'X',
        'metadataJson': '[1,2]',
      });
      expect(listMeta.tone, '');
    });

    test('option set kind parsing and catalog membership', () {
      expect(OptionSetKind.parse('STATUS'), OptionSetKind.status);
      expect(OptionSetKind.parse(' enum '), OptionSetKind.enumeration);
      expect(OptionSetKind.parse('bogus'), OptionSetKind.checklist);
      expect(OptionSetKind.parse(null), OptionSetKind.checklist);

      final lockedEnum = OptionSet.fromJson({
        'id': 's1',
        'code': 'SEVERITY',
        'nameEn': 'Severity',
        'setKind': 'CHECKLIST',
        'codeLocked': 'yes',
        'valuesCount': 3,
      });
      expect(lockedEnum.codeLocked, isTrue);
      expect(lockedEnum.isEnumCatalog, isTrue);
      expect(lockedEnum.isChecklistCatalog, isFalse);
      expect(lockedEnum.effectiveValuesCount, 3);

      final withValues = OptionSet.fromJson({
        'code': 'CUSTOM',
        'values': [
          {'code': 'A'},
          {'code': 'B'},
        ],
        'valuesCount': 9,
        'translations': {
          'name': {'es': 'Personalizado'},
        },
      });
      expect(withValues.effectiveValuesCount, 2, reason: 'embedded rows win');
      expect(withValues.isChecklistCatalog, isTrue);
      expect(withValues.nameFor('es'), 'Personalizado');
      expect(withValues.nameFor('en'), '');
    });

    test('document type and seed result', () {
      final doc = ReportDocumentType.fromJson({
        'id': 'd1',
        'code': 'INVOICE',
        'nameEn': 'Invoice',
        'required': true,
        'sortOrder': '4',
      });
      expect(doc.nameEn, 'Invoice');
      expect(doc.required, isTrue);
      expect(doc.sortOrder, 4);

      final seed = SeedResult.fromJson({
        'created': 2,
        'skipped': '1',
        'errors': ['boom', 7],
      });
      expect(seed.created, 2);
      expect(seed.errors, ['boom', '7']);
    });
  });

  group('governance models', () {
    test('health check entity resolution chain', () {
      HealthCheck check(String code, [String entityType = '']) =>
          HealthCheck.fromJson({'code': code, 'entityType': entityType});
      expect(check('X', ' item ').resolvedEntityType, 'ITEM');
      expect(check('TEMPLATE_COUNT').resolvedEntityType, 'TEMPLATE');
      expect(check('OPTION_SETS').resolvedEntityType, 'OPTION_SET');
      expect(check('LANGUAGE_GAP').resolvedEntityType, 'LANGUAGE');
      expect(check('TRANSLATION_STALE').resolvedEntityType, 'LANGUAGE');
      expect(check('DOCUMENT_TYPES').resolvedEntityType, 'DOCUMENT_TYPE');
      expect(check('CATEGORY_EMPTY').resolvedEntityType, 'CATEGORY');
      expect(check('ITEM_NO_BANDS').resolvedEntityType, 'ITEM');
      expect(check('MEASUREMENT_ORPHAN').resolvedEntityType, 'ITEM');
      expect(check('SAFETY_EVIDENCE_GAP').resolvedEntityType, 'ITEM');
      expect(check('OTHER').resolvedEntityType, '');
      expect(check('X', 'ITEM').ok, isFalse);

      final healthy = HealthCheck.fromJson({'severity': 'OK'});
      expect(healthy.ok, isTrue);
    });

    test('config health, impact and release', () {
      final health = ConfigHealth.fromJson({
        'healthy': true,
        'checks': [
          {
            'code': 'A',
            'severity': 'OK',
            'affected': '2',
            'references': ['i1'],
          },
        ],
      });
      expect(health.healthy, isTrue);
      expect(health.checks.single.affected, 2);
      expect(ConfigHealth.fromJson({}).healthy, isFalse);

      final impact = ImpactAnalysis.fromJson({
        'entityType': 'ITEM',
        'entityId': 'i1',
        'blocked': true,
        'affectedTemplates': 1,
        'templateCodes': ['T1'],
      });
      expect(impact.blocked, isTrue);
      expect(impact.templateCodes, ['T1']);
      expect(impact.affectedJobs, 0);

      final release = ConfigRelease.fromJson({
        'id': 'r1',
        'entityType': 'TEMPLATE',
        'status': 'DRAFT',
      });
      expect(release.entityType, 'TEMPLATE');
      expect(release.createdBy, '');
    });
  });

  group('language and coverage models', () {
    test('app coverage row missing clamps at zero', () {
      final row = AppCoverageRow.fromJson({
        'app': 'technician',
        'translated': 8,
        'total': 10.0,
        'catalog': true,
      });
      expect(row.missing, 2);
      expect(
        AppCoverageRow.fromJson({'translated': 9, 'total': 10}).missing,
        1,
      );
      expect(
        const AppCoverageRow(
          app: 'x',
          translated: 5,
          total: 3,
          catalog: false,
        ).missing,
        0,
      );
      expect(AppCoverageRow.fromJson({'app': 'x'}).translated, 0);
    });

    test('catalog entry defaults and rtl detection', () {
      final entry = LanguageCatalogEntry.fromJson({
        'code': 'ar',
        'name': 'Arabic',
        'nativeName': 'العربية',
        'direction': 'RTL',
        'added': true,
      });
      expect(entry.isRtl, isTrue);
      expect(entry.displayName, 'العربية');

      final bare = LanguageCatalogEntry.fromJson({
        'code': 'es',
        'name': 'Spanish',
      });
      expect(bare.direction, 'ltr');
      expect(bare.isRtl, isFalse);
      expect(bare.displayName, 'Spanish');
      expect(bare.added, isFalse);
    });

    test('platform language flags and status getters', () {
      final live = PlatformLanguage.fromJson({
        'code': 'es',
        'nativeName': 'Español',
        'direction': 'ltr',
        'default': 'yes',
        'status': '',
      });
      expect(live.isDefault, isTrue);
      expect(live.isLive, isTrue, reason: 'empty status defaults to LIVE');
      expect(live.active, isTrue, reason: 'active defaults true');
      expect(live.displayName, 'Español');

      final setup = PlatformLanguage.fromJson({
        'code': 'zz',
        'isDefault': 0,
        'status': 'TRANSLATING',
        'active': false,
      });
      expect(setup.isDefault, isFalse);
      expect(setup.isInSetup, isTrue);
      expect(
        setup.displayName,
        'zz',
        reason: 'empty native name falls back to code',
      );

      const retired = PlatformLanguage(
        code: 'fr',
        nativeName: '',
        direction: 'ltr',
        active: false,
        isDefault: false,
        sortOrder: 0,
        status: 'RETIRED',
      );
      expect(retired.isRetired, isTrue);
    });

    test('ui coverage ratio, entity readiness and language readiness', () {
      expect(
        UiMessageCoverage.fromJson({
          'total': '4',
          'approved': 3,
          'changedKeys': 1,
        }).ratio,
        0.75,
      );
      expect(UiMessageCoverage.fromJson({}).ratio, 1);
      expect(UiMessageCoverage.fromJson({'total': 2, 'approved': 9}).ratio, 1);
      expect(UiMessageCoverage.fromJson({'changed': 2}).changed, 2);

      expect(EntityReadiness.fromJson({'total': 2, 'approved': 5}).missing, 0);
      expect(EntityReadiness.fromJson({'total': 5, 'approved': 2}).missing, 3);

      final readiness = LanguageReadiness.fromJson({
        'code': 'es',
        'nativeName': 'Español',
        'readinessPercent': 100,
        'isDefault': true,
        'uiMessages': {'total': 4, 'approved': 4},
        'content': {
          'ITEM': {'total': 3, 'approved': 2},
          'CATEGORY': {'total': 2, 'approved': 2},
        },
        'blockers': [
          {'code': 'UI_GAP', 'tab': 'ui', 'count': 1, 'message': 'm'},
        ],
      });
      expect(readiness.language, 'es', reason: 'language falls back to code');
      expect(readiness.ready, isFalse, reason: 'blocker present');
      expect(readiness.contentTotal, 5);
      expect(readiness.contentApproved, 4);
      expect(readiness.blockers.single.code, 'UI_GAP');

      final ready = LanguageReadiness.fromJson({
        'language': 'en',
        'readinessPercent': 100,
      });
      expect(ready.ready, isTrue);
      expect(ready.displayName, 'en');
    });

    test('translation coverage namespaces and me language', () {
      final coverage = TranslationCoverage.fromJson({
        'languages': ['es', 'fr'],
        'namespaces': {
          'common': {
            'total': 10,
            'missing': ['a', 'b'],
          },
        },
      });
      expect(coverage.languages, ['es', 'fr']);
      expect(coverage.namespaces['common']?.missing, ['a', 'b']);
      expect(TranslationCoverage.fromJson({}).namespaces, isEmpty);

      final me = MeLanguage.fromJson({
        'language': 'ar',
        'direction': 'rtl',
        'fallback': 'en',
      });
      expect(me.language, 'ar');
      expect(MeLanguage.fromJson({}).fallback, '');
    });
  });

  group('overview summary shapes', () {
    test('count-or-length and count-map variants', () {
      final workshops = OverviewWorkshops.fromJson({
        'total': ['a', 'b', 'c'],
        'active': '2',
      });
      expect(workshops.total, 3);
      expect(workshops.active, 2);

      final jobsFromMap = OverviewJobs.fromJson({
        'active': 1,
        'pending_review': 4,
        'byStatus': {
          'OPEN': 3,
          'DONE': {'count': '7'},
          'LABELLED': {'label': 'Review', 'value': 2},
        },
      });
      expect(jobsFromMap.pendingReview, 4);
      expect(jobsFromMap.byStatus, {'OPEN': 3, 'DONE': 7, 'Review': 2});

      final jobsFromList = OverviewJobs.fromJson({
        'by_status': [
          {'label': 'A', 'count': 2},
          {'status': 'B', 'value': 3},
          {'month': '2026-01', 'total': 4},
          {'name': 'D', 'count': 5},
          {'count': 9},
          'junk',
        ],
      });
      expect(jobsFromList.byStatus, {'A': 2, 'B': 3, '2026-01': 4, 'D': 5});

      final reports = OverviewReports.fromJson({
        'published': 6,
        'monthly': [
          {'month': '2026-02', 'count': 1},
        ],
      });
      expect(reports.byMonth, {'2026-02': 1});
    });

    test('checklist health derivation and flag coercion', () {
      expect(OverviewChecklist.fromJson({}).healthy, isTrue);
      expect(OverviewChecklist.fromJson({'issues': 2}).healthy, isFalse);
      expect(
        OverviewChecklist.fromJson({
          'issues': ['a'],
        }).issues,
        1,
      );
      expect(
        OverviewChecklist.fromJson({'healthy': 'yes', 'issues': 2}).healthy,
        isTrue,
      );
      expect(
        OverviewChecklist.fromJson({'healthy': 0, 'issues': 0}).healthy,
        isFalse,
      );
    });

    test('activity, alert, metric card and localized alert fallbacks', () {
      final entry = OverviewActivityEntry.fromJson({
        'id': 'a1',
        'actorRole': 'ADMIN',
        'at': '2026-01-01',
      });
      expect(entry.actor, 'ADMIN');
      expect(entry.occurredAt, '2026-01-01');

      final alert = OverviewAlert.fromJson({
        'severity': 'WARN',
        'title_key': 'k.title',
        'body_key': 'k.body',
        'link': '/items',
        'args': {'n': 1},
      });
      expect(alert.route, '/items');
      expect(alert.titleKey, 'k.title');
      expect(alert.args['n'], 1);

      final pathAlert = OverviewAlert.fromJson({'path': '/x'});
      expect(pathAlert.route, '/x');

      final card = OverviewMetricCard.fromJson({
        'code': 'WORKSHOPS',
        'labelKey': 'k',
        'value': '12',
        'order': '1',
      });
      expect(card.value, '12');
      expect(card.tone, '');

      final localized = OverviewLocalizedAlert.fromJson({
        'code': 'C1',
        'severity': 'WARN',
        'titleKey': 't',
        'args': {'count': 3, 'empty': null},
        'action': {'labelKey': 'go', 'route': '/go'},
      });
      expect(localized.args, {'count': '3', 'empty': ''});
      expect(localized.actionRoute, '/go');
    });

    test('summary filters empty cards/alerts and empty state', () {
      final summary = OverviewSummary.fromJson({
        'metricCards': [
          {'code': 'A', 'value': '1'},
          {'code': '', 'value': ''},
        ],
        'localizedAlerts': [
          {'code': 'X', 'titleKey': 'present'},
          {'code': 'Y'},
        ],
        'recent_activity': [
          {'id': 'a1', 'action': 'CREATED'},
        ],
      });
      expect(summary.metricCards.single.code, 'A');
      expect(summary.localizedAlerts.single.code, 'X');
      expect(summary.recentActivity.single.id, 'a1');
      expect(summary.isEmpty, isFalse, reason: 'recent activity present');

      final bare = OverviewSummary.fromJson({});
      expect(bare.isEmpty, isTrue);
      expect(OverviewSummary.empty.isEmpty, isTrue);
      expect(OverviewSummary.empty.checklist.healthy, isTrue);
    });
  });

  group('template and equipment models', () {
    test('template summary version getters and submitted fields', () {
      final summary = PlatformTemplateSummary.fromJson({
        'id': 't1',
        'code': 'STD',
        'name': 'Standard',
        'description': '  ',
        'status': 'PENDING_APPROVAL',
        'currentVersionNo': '3',
        'submittedById': ' u1 ',
        'submittedBy': 'Admin',
        'submittedAt': '2026-01-01',
        'versions': [
          {'id': 'v2', 'status': 'PUBLISHED'},
          {'id': 'v3', 'status': 'DRAFT'},
          {'id': 'v4', 'status': 'PENDING_APPROVAL'},
        ],
      });
      expect(summary.description, isNull);
      expect(summary.currentVersionNo, 3);
      expect(summary.submittedById, 'u1');
      expect(summary.latestVersion?.id, 'v2');
      expect(summary.draftVersion?.id, 'v3');
      expect(summary.pendingApprovalVersion?.id, 'v4');
      expect(summary.isRetired, isFalse);

      const blank = PlatformTemplateSummary(
        id: 'x',
        code: 'C',
        name: 'N',
        status: 'RETIRED',
        versionCount: 0,
        versions: [],
        categories: [],
      );
      expect(blank.latestVersion, isNull);
      expect(blank.isRetired, isTrue);
    });

    test('template version status flags and nested categories', () {
      final version = PlatformTemplateVersion.fromJson({
        'id': 'v1',
        'templateId': 't1',
        'versionNo': 2,
        'status': 'PENDING_APPROVAL',
        'publishedAt': ' 2026-01-01 ',
        'publishedBy': '',
        'categories': [
          {
            'categoryId': 'c1',
            'categoryCode': 'BRK',
            'name': 'Brakes',
            'included': 'yes',
            'items': [
              {'id': 'ti1', 'itemCode': 'BRK-01', 'included': 0},
              {'id': 'ti2', 'itemCode': 'BRK-02'},
            ],
          },
        ],
      });
      expect(version.isPendingApproval, isTrue);
      expect(version.isDraft, isFalse);
      expect(version.publishedAt, '2026-01-01');
      expect(version.publishedBy, isNull);
      final category = version.categories.single;
      expect(category.included, isTrue);
      expect(category.items.first.included, isFalse);
      expect(
        category.items.last.included,
        isTrue,
        reason: 'absent included defaults true',
      );
      expect(category.items.first.itemCode, 'BRK-01');

      for (final status in ['DRAFT', 'PUBLISHED']) {
        final v = PlatformTemplateVersion.fromJson({'status': status});
        expect(v.isDraft, status == 'DRAFT');
        expect(v.isPublished, status == 'PUBLISHED');
      }
    });

    test('equipment display label fallback', () {
      final equipment = PlatformEquipment.fromJson({
        'id': 'e1',
        'code': 'LIFT',
        'status': '',
        'labelEn': ' Lift ',
        'label': '  ',
      });
      expect(equipment.status, 'ACTIVE');
      expect(equipment.displayLabel, 'Lift');

      const labelled = PlatformEquipment(
        id: 'e2',
        code: 'RAM',
        status: 'ACTIVE',
        sortOrder: 1,
        label: ' Ramp ',
      );
      expect(labelled.displayLabel, 'Ramp');
    });
  });

  group('dashboard models', () {
    test('full dashboard payload parses every section', () {
      final dashboard = PlatformDashboard.fromJson({
        'days': '14',
        'generatedAt': '2026-01-15',
        'today': {'date': '2026-01-15', 'created': 3, 'published': 2},
        'previousCreated': 1,
        'previousPublished': 0,
        'trend': [
          <String, dynamic>{
            'date': '2026-01-14',
            'created': '1',
            'published': 0,
          },
          'junk',
        ],
        'turnaround': {'averageMinutes': 90, 'sampleSize': 4},
        'quality': {
          'averageScore': '82',
          'scoredJobs': 5,
          'safetyCappedJobs': 1,
          'grades': [
            <String, dynamic>{'grade': 'B', 'count': 2},
          ],
        },
        'workshops': {
          'total': 2,
          'active': 1,
          'disabled': 1,
          'createdInRange': 1,
          'top': [
            <String, dynamic>{'id': 'w1', 'name': 'Alpha', 'jobs': 7},
          ],
        },
        'staff': {'admins': 2, 'technicians': 6, 'createdInRange': 1},
        'jobs': {
          'total': 10,
          'active': 4,
          'pendingReview': 1,
          'published': 5,
          'publishedInRange': 2,
          'byStatus': {'OPEN': '3'},
        },
        'config': {
          'templates': 1,
          'templateVersions': 3,
          'categories': 4,
          'items': 20,
          'languagesLive': 2,
          'languagesTranslating': 1,
          'languagesReview': 0,
          'languagesDraft': 1,
        },
        'reports': {
          'versions': 8,
          'published': 5,
          'documents': 9,
          'readyDocuments': 7,
          'failedDocuments': 1,
          'exportBytes': 1000,
          'activeLinks': 3,
          'revokedLinks': 1,
        },
        'topTemplates': [
          <String, dynamic>{
            'templateId': 't1',
            'name': 'Std',
            'jobs': 4,
            'published': 2,
          },
        ],
        'activity': [
          <String, dynamic>{
            'at': '2026-01-15T10:00:00',
            'actor': 'Admin',
            'action': 'CREATED',
            'entityType': 'ITEM',
            'entityId': 'i1',
          },
        ],
      });
      expect(dashboard.days, 14);
      expect(dashboard.today.created, 3);
      expect(dashboard.today.day, DateTime(2026, 1, 15));
      expect(
        dashboard.trend.length,
        1,
        reason: 'non-map rows filtered by whereType',
      );
      expect(dashboard.turnaround.averageMinutes, 90);
      expect(dashboard.quality.averageScore, 82);
      expect(dashboard.quality.grades.single.grade, 'B');
      expect(dashboard.workshops.top.single.name, 'Alpha');
      expect(dashboard.jobs.byStatus, {'OPEN': 3});
      expect(dashboard.config.languagesLive, 2);
      expect(dashboard.reports.exportBytes, 1000);
      expect(dashboard.topTemplates.single.published, 2);
      expect(dashboard.activity.single.occurredAt, isNotNull);
    });

    test('dashboard empty payload and scalar fallbacks', () {
      final bare = PlatformDashboard.fromJson({});
      expect(bare.days, 0);
      expect(bare.today.date, '');
      expect(bare.turnaround.averageMinutes, isNull);
      expect(bare.quality.averageScore, isNull);
      expect(bare.trend, isEmpty);

      expect(PlatformFlowDay.fromJson({'date': 'nope'}).day, isNull);
      expect(PlatformDashboardActivity.fromJson({}).occurredAt, isNull);
      expect(
        PlatformDashboardActivity.fromJson({'at': 'not-a-date'}).occurredAt,
        isNull,
      );
      expect(
        PlatformTurnaround.fromJson({'averageMinutes': 'x'}).averageMinutes,
        0,
      );
    });
  });

  group('catalogue, audit page and hierarchy models', () {
    test('catalogue entry values and audit page defaults', () {
      final entry = PlatformCatalogueEntry.fromJson({
        'id': 's1',
        'code': 'SEVERITY',
        'sortOrder': 1.0,
        'values': [
          {'id': 'v1', 'code': 'MINOR', 'labelEn': 'Minor'},
        ],
      });
      expect(entry.sortOrder, 1);
      expect(entry.values.single.labelEn, 'Minor');
      expect(PlatformCatalogueEntry.fromJson({'id': 's2'}).values, isEmpty);

      final page = AuditEventPage.fromJson({
        'items': [
          {
            'id': 'a1',
            'action': 'CREATE',
            'actorUserId': ' u1 ',
            'workshopId': '',
          },
        ],
        'total': 5,
      });
      expect(page.total, 5);
      expect(page.size, 25, reason: 'zero size defaults to 25');
      expect(page.items.single.actorUserId, 'u1');
      expect(page.items.single.workshopId, isNull);
      expect(AuditEventPage.fromJson({}).items, isEmpty);
    });

    test('hierarchy response, workshop and account defaults', () {
      final response = HierarchyResponse.fromJson({
        'workshops': [
          {
            'id': 'w1',
            'name': 'Alpha',
            'status': 'ACTIVE',
            'memberCount': 3,
            'admins': [
              {'userId': 'u1', 'email': 'a@x.test'},
            ],
            'technicians': [
              {'userId': 'u2', 'role': 'TECHNICIAN'},
            ],
            'pendingInvitations': [
              {'userId': 'u3'},
            ],
          },
        ],
        'totalWorkshops': 1,
        'totalAccounts': 3,
      });
      expect(response.totalAccounts, 3);
      final workshop = response.workshops.single;
      expect(workshop.allAccounts.length, 3);
      expect(workshop.autoSyncMasterCatalog, isTrue);
      expect(workshop.admins.single.role, 'TECHNICIAN', reason: 'role default');
      expect(workshop.admins.single.status, 'ACTIVE', reason: 'status default');
      expect(workshop.technicians.single.primary, isFalse);

      final bare = HierarchyResponse.fromJson({});
      expect(bare.workshops, isEmpty);
      expect(bare.totalWorkshops, 0);
    });

    test('master inspection item title/name resolution', () {
      final byTitle = MasterInspectionItem.fromJson({
        'id': 'i1',
        'code': 'X',
        'title': 'Title wins',
        'name': 'Name loses',
        'translations': {'es': 42},
      });
      expect(byTitle.name, 'Title wins');
      expect(byTitle.title, 'Title wins');
      expect(byTitle.category, 'General');
      expect(byTitle.requirementLevel, 'Standard');
      expect(byTitle.translations['es'], '42');
      expect(byTitle.toJson()['title'], 'Title wins');

      final byName = MasterInspectionItem.fromJson({'name': 'Only name'});
      expect(byName.name, 'Only name');
      expect(MasterInspectionItem.fromJson({}).name, '');
    });
  });

  group('manual translation and review models', () {
    test('manual unit text/body fallback and flag coercion', () {
      final fromBody = ManualTranslationUnit.fromJson({
        'entityType': 'ITEM',
        'entityId': 'i1',
        'field': 'label',
        'sourceText': 'Brake',
        'body': 'Freno',
        'safetyCritical': 'yes',
      });
      expect(fromBody.text, 'Freno');
      expect(fromBody.safetyCritical, isTrue);
      expect(fromBody.key, 'ITEM/i1/label');
      expect(fromBody.hasTranslation, isTrue);
      expect(fromBody.hasStatus, isFalse);

      final blankText = ManualTranslationUnit.fromJson({
        'text': '   ',
        'body': 'Hola',
        'status': ' REVIEWED ',
        'safetyCritical': 1,
      });
      expect(blankText.text, 'Hola');
      expect(blankText.status, 'REVIEWED');
      expect(blankText.isMissing, isFalse);

      final missing = ManualTranslationUnit.fromJson({'entityType': 'ITEM'});
      expect(missing.isMissing, isTrue);
      expect(missing.safetyCritical, isFalse);
    });

    test('manual unit identity, copyWith and page parsing', () {
      const sparse = ManualTranslationUnit(
        entityType: '',
        entityId: '',
        field: '',
        sourceText: '',
        text: 'Hola',
      );
      const full = ManualTranslationUnit(
        entityType: 'ITEM',
        entityId: 'i1',
        field: 'label',
        sourceText: 'Brake',
        status: 'REVIEWED',
        safetyCritical: true,
      );
      final completed = sparse.withIdentity(full);
      expect(completed.entityType, 'ITEM');
      expect(completed.sourceText, 'Brake');
      expect(completed.text, 'Hola', reason: 'own text wins');
      expect(completed.safetyCritical, isTrue);

      final copied = full.copyWith(text: 'Nuevo');
      expect(copied.text, 'Nuevo');
      expect(copied.status, 'REVIEWED', reason: 'unset fields keep values');
      expect(full.copyWith().text, isNull);

      final page = ManualTranslationPage.fromJson({
        'lang': 'es',
        'total': '41',
        'items': [
          {'entityType': 'ITEM', 'field': 'label'},
          'junk',
        ],
      });
      expect(page.total, 41);
      expect(page.items.length, 1, reason: 'non-map rows filtered');

      final summary = ManualTranslationSummary.fromPages(
        all: page,
        missing: ManualTranslationPage.fromJson({'total': 40}).items.isEmpty
            ? const ManualTranslationPage(
                lang: 'es',
                total: 40,
                page: 0,
                size: 0,
                items: [],
              )
            : page,
      );
      expect(summary.translated, 1);
      expect(
        const ManualTranslationSummary(total: 3, missing: 9).translated,
        0,
        reason: 'missing above total clamps to zero',
      );
    });

    test('manual query equality and hash', () {
      const a = ManualTranslationQuery(lang: 'es', entityType: 'ITEM', page: 1);
      const b = ManualTranslationQuery(lang: 'es', entityType: 'ITEM', page: 1);
      const c = ManualTranslationQuery(lang: 'es', entityType: 'ITEM', page: 2);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
      const Object other = 'not-a-query';
      expect(a == other, isFalse);
    });

    test('translation review item, summary clamps and job progress', () {
      final item = TranslationReviewItem.fromJson({
        'entityType': 'ITEM',
        'entityId': 'i1',
        'field': 'label',
        'lang': 'es',
        'body': 'Freno',
        'safetyCritical': true,
      });
      expect(item.id, 'ITEM/i1/label/es');
      expect(item.safetyCritical, isTrue);

      final summary = TranslationReviewSummary.fromJson({
        'lang': 'es',
        'states': {'PENDING_REVIEW': 2, 'REVIEWED': 3, 7: 9, 'STR': '9'},
        'targets': 4,
        'jobs': {'pending': 1, 'running': 1, 'done': 6, 'failed': 2},
      });
      expect(summary.total, 5);
      expect(summary.covered, 4, reason: 'covered never exceeds targets');
      expect(summary.missing, 0);
      expect(summary.countOf('REVIEWED'), 3);
      expect(summary.countOf('NOPE'), 0);
      expect(summary.jobs.total, 10);
      expect(summary.jobs.active, 2);
      expect(summary.jobs.fraction, 0.6);

      final noTargets = TranslationReviewSummary.fromJson({
        'states': {'REVIEWED': 2},
      });
      expect(noTargets.covered, 2);
      expect(noTargets.missing, 0);
      expect(noTargets.jobs.fraction, 0);
      expect(const TranslationJobProgress.empty().total, 0);

      expect(
        FailedTranslationJob.fromJson({'entityType': 'ITEM', 'error': 'boom'})
            .error,
        'boom',
      );
      final bulk = BulkApproveResult.fromJson({
        'approved': '4',
        'lang': 'es',
        'dryRun': true,
      });
      expect(bulk.approved, 4);
      expect(bulk.dryRun, isTrue);
      final backfill = ContentBackfillResult.fromJson({
        'enqueued': 3,
        'skipped': 1.0,
      });
      expect(backfill.skipped, 1);
      expect(TranslationReviewState.filters, [
        'PENDING_REVIEW',
        'REVIEWED',
        'STALE',
      ]);
      expect(TranslationReviewAction.edit, 'EDIT');
    });
  });
}
