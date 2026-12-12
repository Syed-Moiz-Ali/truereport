import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/templates/template_builder_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _en = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'templatesScopeWorkshop': 'Workshop',
  'templatesScopePlatform': 'Platform',
  'templatesItemOne': '{count} item',
  'templatesItemMany': '{count} items',
  'templatesEvidence': 'Evidence',
  'templatesRequirementRequired': 'Required',
  'templatesRequirementOptional': 'Optional',
  'templatesRequirementMinPhotos': 'Required min {count}',
  'templateBuilderNew': 'New template',
  'templateBuilder': 'Template Builder',
  'templateBuilderSaveDraft': 'Save draft',
  'templateBuilderCreate': 'Create template',
  'templateBuilderCategories': 'Categories',
  'templateBuilderChecklist': 'Checklist',
  'templateBuilderSelected': 'Selected',
  'templateBuilderNoItems': 'No items selected',
  'templateBuilderReadOnly': 'Platform template — clone to edit',
  'templateBuilderVersions': 'Versions',
  'templateBuilderPublishConfirm': 'Publish this template?',
  'templatesResultOne': '{count} result',
  'templatesResultMany': '{count} results',
  'templatesVersionCurrent': 'Current',
  'templatesSelectedOf': 'Selected {selected} of {total}',
  'templateName': 'Template name',
  'templateDescription': 'Description',
  'serviceType': 'Service type',
  'vehicleType': 'Vehicle type',
  'searchItems': 'Search items',
  'publishTemplate': 'Publish',
  'published': 'Published',
  'tmplDuplicate': 'Clone',
  'retire': 'Retire',
  'cancel': 'Cancel',
  'preview': 'Preview',
  'createDraft': 'Create draft',
  'readOnlyVersion': 'Read-only version',
  'commonBack': 'Back',
  'moveUp': 'Move up',
  'moveDown': 'Move down',
  'remove': 'Remove',
  'noItems': 'No items',
  'noResults': 'No results',
  'technicianClear': 'Clear',
  'dashAgoMinutes': '{count}m ago',
  'dashAgoHours': '{count}h ago',
  'dashAgoDays': '{count}d ago',
};

const Map<String, String> _ar = <String, String>{
  'dashboardTab': 'نظرة عامة',
  'jobsTab': 'المهام',
  'staffTab': 'الموظفون',
  'templatesTab': 'القوالب',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'navMain': 'التنقل الرئيسي',
  'jobsNotificationsTab': 'الإشعارات',
  'templatesScopeWorkshop': 'الورشة',
  'templatesScopePlatform': 'المنصة',
  'templatesItemOne': '{count} عنصر',
  'templatesItemMany': '{count} عناصر',
  'templatesEvidence': 'الدليل',
  'templatesRequirementRequired': 'مطلوب',
  'templatesRequirementOptional': 'اختياري',
  'templatesRequirementMinPhotos': 'مطلوب {count} كحد أدنى',
  'templateBuilderNew': 'قالب جديد',
  'templateBuilder': 'منشئ القوالب',
  'templateBuilderSaveDraft': 'حفظ المسودة',
  'templateBuilderCreate': 'إنشاء قالب',
  'templateBuilderCategories': 'الفئات',
  'templateBuilderChecklist': 'قائمة الفحص',
  'templateBuilderSelected': 'المحددة',
  'templateBuilderNoItems': 'لم يتم تحديد عناصر',
  'templateBuilderReadOnly': 'قالب المنصة — انسخ للتعديل',
  'templateBuilderVersions': 'الإصدارات',
  'templateBuilderPublishConfirm': 'هل تريد نشر هذا القالب؟',
  'templatesResultOne': '{count} نتيجة',
  'templatesResultMany': '{count} نتائج',
  'templatesVersionCurrent': 'الحالي',
  'templatesSelectedOf': 'المحدد {selected} من {total}',
  'templateName': 'اسم القالب',
  'templateDescription': 'الوصف',
  'serviceType': 'نوع الخدمة',
  'vehicleType': 'نوع المركبة',
  'searchItems': 'بحث في العناصر',
  'publishTemplate': 'نشر',
  'published': 'منشور',
  'tmplDuplicate': 'نسخ',
  'retire': 'أرشفة',
  'cancel': 'إلغاء',
  'preview': 'معاينة',
  'createDraft': 'إنشاء مسودة',
  'readOnlyVersion': 'إصدار للقراءة فقط',
  'commonBack': 'رجوع',
  'moveUp': 'لأعلى',
  'moveDown': 'لأسفل',
  'remove': 'إزالة',
  'noItems': 'لا توجد عناصر',
  'noResults': 'لا توجد نتائج',
  'technicianClear': 'مسح',
  'dashAgoMinutes': 'منذ {count} د',
  'dashAgoHours': 'منذ {count} س',
  'dashAgoDays': 'منذ {count} ي',
};

PublishedItem _pubItem(
  String id,
  String code,
  String catId,
  String catName,
  String label,
) =>
    PublishedItem(
      itemId: 'item-$id',
      versionId: id,
      stableCode: code,
      categoryId: catId,
      categoryLabelEn: catName,
      categoryLabelAr: '',
      labelEn: label,
      labelAr: '',
      sampleData: false,
      version: ItemVersion.fromJson(<String, dynamic>{
        'id': id,
        'versionNo': 1,
        'status': 'PUBLISHED',
        'resultOptions': <String>['PASS', 'ATTENTION'],
        'noteRequirement': 'OPTIONAL',
        'evidenceRequirement': 'PHOTO',
        'minPhotos': 1,
        'translations': <String, dynamic>{
          'label': <String, dynamic>{'en': label},
        },
      }),
    );

final _categories = <Category>[
  const Category(
    id: 'cat-eng',
    slug: 'ENGINE',
    status: 'ACTIVE',
    sortOrder: 0,
    labelEn: 'Engine & Electrical',
    labelAr: '',
    itemCount: 2,
  ),
  const Category(
    id: 'cat-brk',
    slug: 'BRAKES',
    status: 'ACTIVE',
    sortOrder: 1,
    labelEn: 'Brakes & Tires',
    labelAr: '',
    itemCount: 1,
  ),
];

final _catalog = <PublishedItem>[
  _pubItem('iv-1', 'ENG-01', 'cat-eng', 'Engine & Electrical', 'Engine Oil Level'),
  _pubItem('iv-2', 'ENG-02', 'cat-eng', 'Engine & Electrical', 'Coolant Reservoir'),
  _pubItem('iv-3', 'BRK-01', 'cat-brk', 'Brakes & Tires', 'Front Brake Pads'),
];

const _draftTemplate = TemplateDetail(
  id: 'tpl-1',
  code: 'WS-50',
  scope: TemplateScope.workshop,
  name: '50-Point Pre-Purchase',
  description: 'Full pre-purchase inspection checklist',
  serviceType: 'PRE_PURCHASE',
  vehicleType: 'CAR',
  status: 'DRAFT',
  currentPublishedVersionId: 'ver-1',
  versions: [
    TemplateVersionSummary(
      id: 'ver-1',
      versionNo: 1,
      status: 'PUBLISHED',
      publishedAt: '2026-12-08T10:00:00Z',
      itemCount: 2,
    ),
    TemplateVersionSummary(
      id: 'ver-2',
      versionNo: 2,
      status: 'DRAFT',
      publishedAt: '',
      itemCount: 1,
    ),
  ],
  draft: TemplateVersionView(
    id: 'ver-2',
    versionNo: 2,
    status: 'DRAFT',
    publishedAt: '',
    categories: [
      TemplateCategoryView(
        categoryId: 'cat-eng',
        categoryCode: 'ENGINE',
        name: 'Engine & Electrical',
        sortOrder: 0,
        included: true,
      ),
      TemplateCategoryView(
        categoryId: 'cat-brk',
        categoryCode: 'BRAKES',
        name: 'Brakes & Tires',
        sortOrder: 1,
        included: false,
      ),
    ],
    items: [
      TemplateItemView(
        masterItemVersionId: 'iv-1',
        categoryId: 'cat-eng',
        sortOrder: 0,
        stableCode: 'ENG-01',
        categoryLabel: 'Engine & Electrical',
        label: 'Engine Oil Level',
        instruction: '',
        versionNo: 1,
        resultOptions: ['PASS', 'ATTENTION'],
        severityPolicy: '{}',
        reasonCodes: [],
        noteRequirement: 'OPTIONAL',
        evidenceRequirement: 'PHOTO',
        minPhotos: 1,
        equipmentIds: [],
        guideImageId: null,
        sampleData: false,
      ),
    ],
  ),
);

const _platformTemplate = TemplateDetail(
  id: 'tpl-plat',
  code: 'STD-FULL',
  scope: TemplateScope.platform,
  name: 'Platform Annual Safety',
  description: 'Standard platform safety template',
  serviceType: 'SAFETY_CHECK',
  vehicleType: 'SUV',
  status: 'PUBLISHED',
  currentPublishedVersionId: 'ver-p1',
  versions: [
    TemplateVersionSummary(
      id: 'ver-p1',
      versionNo: 1,
      status: 'PUBLISHED',
      publishedAt: '2026-12-08T10:00:00Z',
      itemCount: 1,
    ),
  ],
  draft: null,
);

List<Override> _overrides({
  TemplateDetail? detail,
  Future<TemplateDetail> Function()? detailBuilder,
  List<Category>? categories,
  List<PublishedItem>? items,
}) =>
    [
      ...workshopOverrides(),
      templateDetailProvider.overrideWith(
        (ref, id) => detailBuilder != null
            ? detailBuilder()
            : Future<TemplateDetail>.value(detail ?? _draftTemplate),
      ),
      workshopCategoriesProvider.overrideWith(
        (ref) async => categories ?? _categories,
      ),
      publishedItemsProvider.overrideWith(
        (ref, key) async => items ?? _catalog,
      ),
      statusesProvider.overrideWith((ref, code) async => fixtureJobStatuses),
      reasonsProvider.overrideWith((ref) async => const <Reason>[]),
    ];

Widget _shell(Widget child, {String location = '/workshop/templates/tpl-1'}) =>
    WorkshopAdminShell(location: location, child: child);

void main() {
  testWidgets('builder_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _overrides(),
      messages: _en,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await expectShot(tester, 'goldens/builder_390.png');
  });

  testWidgets('builder_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _overrides(),
      messages: _ar,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await expectShot(tester, 'goldens/builder_390_rtl.png');
  });

  testWidgets('builder_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: _overrides(),
      messages: _en,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await expectShot(tester, 'goldens/builder_390_200.png');
  });

  testWidgets('builder_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: _overrides(),
      messages: _en,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await expectShot(tester, 'goldens/builder_768.png');
  });

  testWidgets('builder_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      overrides: _overrides(),
      messages: _en,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await expectShot(tester, 'goldens/builder_1024.png');
  });

  testWidgets('builder_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _overrides(),
      messages: _en,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await expectShot(tester, 'goldens/builder_1440.png');
  });

  testWidgets('builder_loading', (tester) async {
    final completer = Completer<TemplateDetail>();
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: _overrides(detailBuilder: () => completer.future),
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_en),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: wsTheme(),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            home: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 80));
    await expectShot(tester, 'goldens/builder_loading.png');
  });

  testWidgets('builder_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: _overrides(
        categories: const <Category>[],
        items: const <PublishedItem>[],
      ),
      messages: _en,
      child: _shell(
        const TemplateBuilderPage(),
        location: '/workshop/templates/new',
      ),
    );
    await expectShot(tester, 'goldens/builder_empty.png');
  });

  testWidgets('builder_read_only', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: _overrides(detail: _platformTemplate),
      messages: _en,
      child: _shell(
        const TemplateBuilderPage(templateId: 'tpl-plat'),
        location: '/workshop/templates/tpl-plat',
      ),
    );
    await expectShot(tester, 'goldens/builder_read_only.png');
  });

  testWidgets('builder_selected', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _overrides(),
      messages: _en,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await tester.tap(find.textContaining('Selected'));
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/builder_selected.png');
  });

  testWidgets('builder_publish_confirm', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: _overrides(),
      messages: _en,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await tester.tap(find.byKey(const Key('builder-overflow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/builder_publish_confirm.png');
  });

  testWidgets('builder_versions', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: _overrides(),
      messages: _en,
      child: _shell(const TemplateBuilderPage(templateId: 'tpl-1')),
    );
    await tester.ensureVisible(find.byKey(const Key('builder-version-ver-1')));
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/builder_versions.png');
  });
}
