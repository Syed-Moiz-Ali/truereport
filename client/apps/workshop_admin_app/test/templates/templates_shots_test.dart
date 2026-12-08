import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/templates/template_version_view_page.dart';
import 'package:workshop_admin_app/src/features/templates/templates_tab.dart';
import 'package:workshop_admin_app/src/models.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _enMessages = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'commonBack': 'Back',
  'retryAction': 'Retry',
  'search': 'Search',
  'filterAll': 'All',
  'commonLoadFailed': 'Could not load.',
  'jobsClearFilters': 'Clear filters',
  'newTemplate': 'New template',
  'templatesEmptyTitle': 'No templates yet',
  'templateItemsCount': '{count} items',
  'tmplDuplicate': 'Clone',
  'readOnlyVersion': 'Read-only version',
  'noItems': 'No items',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'templatesTitle': 'Templates',
  'templatesCountSummary': '{workshop} workshop · {platform} platform',
  'templatesScopeWorkshop': 'Workshop',
  'templatesScopePlatform': 'Platform',
  'templatesNoResults': 'No templates match these filters',
  'templatesVersionTitle': 'Version {version}',
  'templatesVersionItems': '{categories} categories · {items} items',
  'tmplPublished': 'Published',
  'tmplDraft': 'Draft',
};

const Map<String, String> _arMessages = <String, String>{
  'dashboardTab': 'نظرة عامة',
  'jobsTab': 'المهام',
  'staffTab': 'الفريق',
  'templatesTab': 'القوالب',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'navMain': 'التنقل الرئيسي',
  'jobsNotificationsTab': 'الإشعارات',
  'commonBack': 'رجوع',
  'search': 'بحث',
  'filterAll': 'الكل',
  'newTemplate': 'قالب جديد',
  'templateItemsCount': '{count} عنصر',
  'tmplDuplicate': 'نسخ',
  'templatesTitle': 'القوالب',
  'templatesCountSummary': '{workshop} للورشة · {platform} للمنصة',
  'templatesScopeWorkshop': 'الورشة',
  'templatesScopePlatform': 'المنصة',
  'templatesVersionTitle': 'الإصدار {version}',
  'templatesVersionItems': '{categories} فئات · {items} عناصر',
  'tmplPublished': 'منشور',
  'tmplDraft': 'مسودة',
};

const List<ReferenceRecord> _templateStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PUBLISHED',
    labelKey: 'tmplPublished',
    tone: 'success',
    order: 1,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'DRAFT',
    labelKey: 'tmplDraft',
    tone: 'warning',
    order: 2,
    selectable: true,
  ),
];

const List<TemplateSummary> _templates = <TemplateSummary>[
  TemplateSummary(
    id: 'tpl-ws-1',
    code: 'PRE_PURCHASE',
    scope: TemplateScope.workshop,
    name: '50-Point Pre-Purchase',
    serviceType: 'PRE_PURCHASE',
    vehicleType: 'PASSENGER',
    status: 'PUBLISHED',
    currentVersion: 3,
    itemCount: 50,
    updatedAt: '',
  ),
  TemplateSummary(
    id: 'tpl-plat-1',
    code: 'ANNUAL_SAFETY',
    scope: TemplateScope.platform,
    name: 'Platform Annual Safety',
    serviceType: 'SAFETY_CHECK',
    vehicleType: 'SUV',
    status: 'DRAFT',
    currentVersion: 1,
    itemCount: 30,
    updatedAt: '',
  ),
];

const TemplateDetail _detail = TemplateDetail(
  id: 'tpl-ws-1',
  code: 'PRE_PURCHASE',
  scope: TemplateScope.workshop,
  name: '50-Point Pre-Purchase',
  description: 'Full inspection',
  serviceType: 'PRE_PURCHASE',
  vehicleType: 'PASSENGER',
  status: 'PUBLISHED',
  currentPublishedVersionId: 'ver-1',
  versions: <TemplateVersionSummary>[],
  draft: null,
);

const TemplateVersionView _versionView = TemplateVersionView(
  id: 'ver-1',
  versionNo: 3,
  status: 'PUBLISHED',
  publishedAt: '2026-12-08',
  categories: <TemplateCategoryView>[
    TemplateCategoryView(
      categoryId: 'cat-1',
      categoryCode: 'BRAKES',
      name: 'Brakes & Tires',
      sortOrder: 1,
      included: true,
    ),
  ],
  items: <TemplateItemView>[
    TemplateItemView(
      masterItemVersionId: 'miv-1',
      categoryId: 'cat-1',
      sortOrder: 1,
      stableCode: 'BRK-01',
      categoryLabel: 'Brakes & Tires',
      label: 'Front brake pads',
      instruction: 'Measure remaining pad thickness',
      versionNo: 2,
      resultOptions: <String>['PASS', 'ATTENTION', 'DEFECT'],
      severityPolicy: 'REQUIRED_ON_DEFECT',
      reasonCodes: <String>['WORN'],
      noteRequirement: 'OPTIONAL',
      evidenceRequirement: 'REQUIRED',
      minPhotos: 2,
      equipmentIds: <String>['eq-1'],
      guideImageId: null,
      sampleData: false,
    ),
  ],
);

List<Override> _shotOverrides({
  List<TemplateSummary>? templates,
  Future<List<TemplateSummary>> Function()? templatesBuilder,
}) {
  return <Override>[
    ...workshopOverrides(),
    templatesProvider.overrideWith(
      (ref) => templatesBuilder != null
          ? templatesBuilder()
          : Future<List<TemplateSummary>>.value(templates ?? _templates),
    ),
    templateDetailProvider.overrideWith((ref, id) async => _detail),
    templateVersionProvider.overrideWith((ref, key) async => _versionView),
    statusesProvider.overrideWith((ref, code) async {
      if (code == 'template') return _templateStatuses;
      return fixtureJobStatuses;
    }),
  ];
}

Widget _shellHost(Widget child, {String location = '/workshop/templates'}) =>
    WorkshopAdminShell(location: location, child: child);

void main() {
  testWidgets('templates_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_390.png'),
    );
  });

  testWidgets('templates_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _shotOverrides(),
      messages: _arMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_390_rtl.png'),
    );
  });

  testWidgets('templates_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_390_200.png'),
    );
  });

  testWidgets('templates_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_768.png'),
    );
  });

  testWidgets('templates_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_1024.png'),
    );
  });

  testWidgets('templates_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_1440.png'),
    );
  });

  testWidgets('templates_loading', (tester) async {
    final never = Completer<List<TemplateSummary>>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(templatesBuilder: () => never.future),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_loading.png'),
    );
  });

  testWidgets('templates_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(templates: const []),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_empty.png'),
    );
  });

  testWidgets('templates_no_results', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab(initialQuery: 'nobody')),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_no_results.png'),
    );
  });

  testWidgets('templates_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
        templatesBuilder: () async => throw Exception('boom'),
      ),
      messages: _enMessages,
      child: _shellHost(const TemplatesTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/templates_error.png'),
    );
  });

  testWidgets('template_version_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(
        const TemplateVersionPage(templateId: 'tpl-ws-1', versionId: 'ver-1'),
        location: '/workshop/templates/tpl-ws-1/versions/ver-1',
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/template_version_390.png'),
    );
  });

  testWidgets('template_version_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(
        const TemplateVersionPage(templateId: 'tpl-ws-1', versionId: 'ver-1'),
        location: '/workshop/templates/tpl-ws-1/versions/ver-1',
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/template_version_1440.png'),
    );
  });

  testWidgets('template_version_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _shotOverrides(),
      messages: _arMessages,
      child: _shellHost(
        const TemplateVersionPage(templateId: 'tpl-ws-1', versionId: 'ver-1'),
        location: '/workshop/templates/tpl-ws-1/versions/ver-1',
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/template_version_390_rtl.png'),
    );
  });
}
