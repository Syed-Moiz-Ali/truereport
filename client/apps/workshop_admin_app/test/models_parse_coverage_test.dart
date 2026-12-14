import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/models.dart';

/// FULLTEST S4 (workshop): models.dart parsing coverage — every DTO's
/// fromJson with full and minimal payloads, defaulting branches,
/// ItemVersion translation resolution (direct / field-map / en fallback),
/// and the small computed getters (retryable, isLive, displayName,
/// preferredLanguage).
void main() {
  group('hierarchy models', () {
    test('full payload parses nested accounts', () {
      final response = HierarchyResponse.fromJson({
        'workshops': [
          {
            'id': 'w1',
            'name': 'Workshop A',
            'branchName': 'Main',
            'status': 'ACTIVE',
            'memberCount': 3,
            'admins': [
              {
                'userId': 'u1',
                'displayName': 'Admin',
                'email': 'a@test',
                'emailMasked': 'a***@test',
                'role': 'WORKSHOP_ADMIN',
                'status': 'ACTIVE',
                'workshopId': 'w1',
                'primary': true,
                'invitationExpiresAt': null,
              },
            ],
            'technicians': [],
            'pendingInvitations': [],
          },
        ],
        'totalWorkshops': 1,
        'totalAccounts': 1,
      });
      expect(response.totalWorkshops, 1);
      expect(response.workshops.single.allAccounts.single.displayName, 'Admin');
    });

    test('minimal payloads default lists and scalars', () {
      final response = HierarchyResponse.fromJson({});
      expect(response.workshops, isEmpty);
      expect(response.totalAccounts, 0);
      final workshop = HierarchyWorkshop.fromJson({'id': 'w', 'name': 'W'});
      expect(workshop.status, 'ACTIVE');
      expect(workshop.memberCount, 0);
      expect(workshop.branchName, isNull);
      final account = PlatformAccount.fromJson({'userId': 'u'});
      expect(account.displayName, '');
      expect(account.emailMasked, '');
      expect(account.primary, isFalse);
      expect(account.workshopId, isNull);
    });
  });

  group('master data models', () {
    test('category, item summary, reason, equipment defaults', () {
      final category = Category.fromJson({
        'id': 'c1',
        'slug': 'brakes',
        'status': 'ACTIVE',
        'sortOrder': 2,
        'labelEn': 'Brakes',
        'labelAr': 'فرامل',
        'itemCount': 4,
      });
      expect(category.itemCount, 4);
      expect(
        Category.fromJson({'id': 'c', 'slug': 's', 'status': 'DRAFT'})
            .sortOrder,
        0,
      );

      final summary = ItemSummary.fromJson({
        'id': 'i1',
        'stableCode': 'BRK-01',
        'categoryId': 'c1',
      });
      expect(summary.status, 'DRAFT');
      expect(summary.currentVersion, isNull);
      expect(summary.sampleData, isFalse);
      expect(summary.updatedAt, '');

      expect(Reason.fromJson({'id': 'r', 'code': 'WORN'}).status, 'ACTIVE');
      expect(Equipment.fromJson({'id': 'e', 'code': 'LIFT'}).labelEn, '');
      final dropdown = Dropdown.fromJson({
        'id': 'd',
        'code': 'ISSUE_TYPE',
        'values': [
          {'id': 'v1', 'code': 'WORN', 'labelEn': 'Worn'},
        ],
      });
      expect(dropdown.values.single.code, 'WORN');
      expect(dropdown.values.single.status, 'ACTIVE');
      expect(DropdownValue.fromJson({'id': 'v', 'code': 'X'}).labelAr, '');
    });

    test('guide image and audit event nullables', () {
      final image = GuideImage.fromJson({
        'id': 'g1',
        'mime': 'image/png',
        'bytes': 123,
        'contentUrl': '/guide/g1/content',
      });
      expect(image.status, 'ACTIVE');
      expect(image.bytes, 123);
      expect(image.licenceNote, isNull);
      expect(image.altEn, '');

      final event = AuditEvent.fromJson({'id': 'a1', 'action': 'CREATED'});
      expect(event.actorRole, isNull);
      expect(event.entityType, isNull);
      expect(event.occurredAt, '');
      expect(event.metadataJson, isNull);

      final staff = StaffMember.fromJson({'userId': 'u1'});
      expect(staff.role, '');
      expect(staff.emailMasked, '');
    });

    test('translation defaults', () {
      final translation = Translation.fromJson({'locale': 'es'});
      expect(translation.label, '');
      expect(translation.instruction, '');
    });
  });

  group('item version translations', () {
    Map<String, dynamic> versionJson(Map<String, dynamic> translations) => {
      'id': 'v1',
      'versionNo': 2,
      'status': 'PUBLISHED',
      'resultOptions': ['DEFECT_FOUND', 'NO_ISSUE_OBSERVED'],
      'reasonCodes': ['WORN'],
      'minPhotos': 2,
      'equipmentIds': ['eq1', 7],
      'translations': translations,
      'labelEn': 'Brake',
      'labelAr': 'فرامل',
      'instructionEn': 'Press',
      'instructionAr': 'اضغط',
    };

    test('locale-shaped translations populate the locale map', () {
      final version = ItemVersion.fromJson(
        versionJson({
          'ar': {'label': 'فرامل', 'instruction': 'اضغط'},
          'es': {'label': 'Freno'},
        }),
      );
      expect(version.translation('ar').label, 'فرامل');
      expect(version.translation('es').label, 'Freno');
      expect(version.resultOptions, contains('DEFECT_FOUND'));
      expect(
        version.equipmentIds,
        contains('7'),
        reason: 'non-string ids stringify',
      );
      expect(version.noteRequirement, 'OPTIONAL');
      expect(version.evidenceRequirement, 'NONE');
      expect(version.publishedAt, isNull);
    });

    test('field-shaped translations resolve through the field map', () {
      final version = ItemVersion.fromJson(
        versionJson({
          'label': {'en': 'Brake', 'ar': 'فرامل'},
          'instruction': {'en': 'Press it'},
        }),
      );
      final arabic = version.translation('ar');
      expect(arabic.label, 'فرامل');
      expect(
        arabic.instruction,
        'Press it',
        reason: 'missing ar instruction falls back to en field text',
      );
      final french = version.translation('fr');
      expect(
        french.label,
        'Brake',
        reason: 'unknown locale falls back to en field text',
      );
    });

    test('ar falls back to labelAr/instructionAr then en', () {
      final version = ItemVersion.fromJson(versionJson({}));
      expect(version.translation('ar').label, 'فرامل');
      expect(version.translation('de').instruction, 'Press');
      final bare = ItemVersion.fromJson({'id': 'v'});
      expect(bare.translation('ar').label, '');
      expect(bare.severityPolicy, '{}');
      expect(bare.minPhotos, 0);
    });

    test('item detail draft getter', () {
      final detail = ItemDetail.fromJson({
        'item': {'id': 'i1', 'stableCode': 'BRK', 'categoryId': 'c1'},
        'versions': [
          {'id': 'v1', 'status': 'PUBLISHED'},
          {'id': 'v2', 'status': 'DRAFT'},
        ],
      });
      expect(detail.draft?.id, 'v2');
      final noDraft = ItemDetail.fromJson({
        'item': {'id': 'i1', 'stableCode': 'BRK', 'categoryId': 'c1'},
        'versions': [],
      });
      expect(noDraft.draft, isNull);
      expect(noDraft.versions, isEmpty);
    });
  });

  group('template models', () {
    test('summary scope absent defaults to workshop; platform detected', () {
      final workshop = TemplateSummary.fromJson({'id': 't1', 'name': 'Mine'});
      expect(workshop.isPlatform, isFalse);
      expect(workshop.status, 'DRAFT');
      final platform = TemplateSummary.fromJson({
        'id': 't2',
        'scope': 'PLATFORM',
        'name': 'Platform Tpl',
        'currentVersion': 3,
        'itemCount': 9,
        'updatedAt': '2026-01-01',
      });
      expect(platform.isPlatform, isTrue);
      expect(platform.currentVersion, 3);
      expect(platform.updatedAt, '2026-01-01');
    });

    test('version summary, category view and item view fallbacks', () {
      final summary = TemplateVersionSummary.fromJson({'id': 'v'});
      expect(summary.versionNo, 0);
      expect(summary.status, 'DRAFT');

      final category = TemplateCategoryView.fromJson({'categoryId': 'c1'});
      expect(category.name, '');
      expect(category.included, isTrue);
      final byEn = TemplateCategoryView.fromJson({'nameEn': 'Brakes'});
      expect(byEn.name, 'Brakes');

      final item = TemplateItemView.fromJson({
        'masterItemVersionId': 'mv1',
        'categoryLabelEn': 'Brakes',
        'labelEn': 'Brake pedal',
        'instructionEn': 'Press',
      });
      expect(item.categoryLabel, 'Brakes');
      expect(item.label, 'Brake pedal');
      expect(item.instruction, 'Press');
      expect(item.noteRequirement, 'NONE');
      expect(item.sampleData, isFalse);
      expect(item.resultOptions, isEmpty);
    });

    test('version view and detail with and without draft', () {
      final view = TemplateVersionView.fromJson({
        'id': 'v1',
        'versionNo': 1,
        'status': 'PUBLISHED',
        'categories': [
          {'categoryId': 'c1', 'name': 'Brakes'},
        ],
        'items': [
          {'masterItemVersionId': 'mv1', 'stableCode': 'BRK'},
        ],
      });
      expect(view.categories.single.name, 'Brakes');
      expect(view.items.single.stableCode, 'BRK');

      final detail = TemplateDetail.fromJson({
        'id': 't1',
        'name': 'Tpl',
        'serviceType': 'FULL',
        'status': 'ACTIVE',
        'versions': [
          {'id': 'v1', 'versionNo': 1, 'status': 'PUBLISHED'},
        ],
        'draft': null,
      });
      expect(detail.draft, isNull);
      expect(detail.isPlatform, isFalse);
      expect(detail.code, '');

      final bare = TemplateDetail.fromJson({'id': 't2'});
      expect(bare.versions, isEmpty);
      expect(bare.currentPublishedVersionId, isNull);
    });

    test('version option parsing', () {
      final option = TemplateVersionOption.fromJson({
        'versionId': 'v1',
        'templateId': 't1',
        'templateName': 'Tpl',
        'versionNo': 2,
        'serviceType': 'FULL',
      });
      expect(option.templateName, 'Tpl');
      expect(option.vehicleType, isNull);
    });
  });

  group('published item and report models', () {
    test('published item embeds its version', () {
      final published = PublishedItem.fromJson({
        'itemId': 'i1',
        'versionId': 'v1',
        'stableCode': 'BRK-01',
        'categoryId': 'c1',
        'sampleData': true,
        'version': {'id': 'v1', 'status': 'PUBLISHED'},
      });
      expect(published.version.id, 'v1');
      expect(published.sampleData, isTrue);
      expect(published.labelEn, '');
    });

    test('report admin preferred language extraction', () {
      ReportAdmin admin(Map<String, dynamic> json) =>
          ReportAdmin.fromJson(json);
      expect(
        admin({
          'content': {'language': ' ar '},
        }).preferredLanguage,
        'ar',
      );
      expect(
        admin({
          'content': {'language': '  '},
        }).preferredLanguage,
        isNull,
      );
      expect(
        admin({
          'content': {'language': 42},
        }).preferredLanguage,
        isNull,
      );
      expect(admin({}).preferredLanguage, isNull);
      final full = admin({
        'reportId': 'r1',
        'jobId': 'j1',
        'reportNumber': 'RPT-1',
        'version': 2,
        'generationStatus': 'READY',
        'attempts': 1,
        'reportReady': true,
        'linkState': 'ACTIVE',
        'snapshotHash': 'abc',
      });
      expect(full.linkState, 'ACTIVE');
      expect(full.generationError, isNull);
      expect(full.publicUrl, isNull);
      expect(admin({}).linkState, 'PENDING_CONSENT');
    });

    test('delivery attempt history and retryable statuses', () {
      final delivery = ReportDelivery.fromJson({
        'id': 'd1',
        'channel': 'EMAIL',
        'status': 'FAILED',
        'attempts': 2,
        'maxAttempts': 5,
        'pdfAttached': true,
        'attemptHistory': [
          {
            'attemptNo': 1,
            'provider': 'fake',
            'status': 'FAILED',
            'errorCode': 'SMTP_DOWN',
            'errorMessage': 'boom',
            'sentAt': '2026-01-01',
          },
        ],
      });
      expect(delivery.retryable, isTrue);
      expect(delivery.attemptHistory.single.errorCode, 'SMTP_DOWN');
      expect(delivery.attemptHistory.single.deliveredAt, '');

      for (final (status, retryable) in [
        ('FAILED', true),
        ('RETRY_PENDING', true),
        ('DEAD_LETTER', true),
        ('SENT', false),
        ('DELIVERED', false),
        ('QUEUED', false),
      ]) {
        expect(
          ReportDelivery.fromJson({'status': status}).retryable,
          retryable,
          reason: status,
        );
      }
    });

    test('link result, channel option and readiness', () {
      final link = ReportLinkResult.fromJson({'state': 'ACTIVE'});
      expect(link.publicUrl, isNull);
      expect(link.pdfDownloadEnabled, isFalse);

      final channel = DeliveryChannelOption.fromJson({
        'channel': ' email ',
        'available': true,
      });
      expect(channel.channel, 'EMAIL');
      expect(DeliveryChannelOption.fromJson({}).available, isFalse);

      final readiness = DeliveryReadiness.fromJson({
        'emailEnabled': true,
        'emailRecipientCount': 2.9,
        'lastOutcome': {'status': 'SENT', 'channel': 'EMAIL'},
      });
      expect(
        readiness.emailRecipientCount,
        2,
        reason: 'num counts truncate to int',
      );
      expect(readiness.smsEnabled, isFalse);
      expect(readiness.lastOutcome?.channel, 'EMAIL');
      expect(readiness.emailRecipientAllowed, isNull);

      final bare = DeliveryReadiness.fromJson({});
      expect(bare.lastOutcome, isNull);
      expect(bare.phoneRecipientCount, 0);
      expect(
        DeliveryReadiness.fromJson({'lastOutcome': 'nope'}).lastOutcome,
        isNull,
      );
    });

    test('workshop language normalization and display name', () {
      final arabic = WorkshopLanguage.fromJson({
        'code': ' ar ',
        'nativeName': 'العربية',
        'direction': 'RTL',
        'status': 'live',
        'active': true,
      });
      expect(arabic.code, 'ar');
      expect(arabic.direction, 'rtl');
      expect(arabic.isLive, isTrue);
      expect(arabic.displayName, 'العربية');

      final bare = WorkshopLanguage.fromJson({'code': 'fr'});
      expect(bare.direction, 'ltr');
      expect(bare.status, 'LIVE');
      expect(
        bare.displayName,
        'FR',
        reason: 'code fallback when native name blank',
      );
      expect(bare.active, isTrue);
    });
  });
}
