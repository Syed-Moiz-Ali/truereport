import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_models.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_providers.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_page.dart';
import 'package:platform_admin_app/src/platform_config_api.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/live_region_probe.dart';
import '../support/overrides.dart';
import '../support/shot.dart';

final Map<String, String> w7bTestMessages = <String, String>{
  ...platformShellMessages,
  'button.retry': 'Retry',
  'button.refresh': 'Refresh',
  'button.save': 'Save',
  'button.cancel': 'Cancel',
  'button.close': 'Close',
  'button.previous': 'Previous',
  'button.next': 'Next',
  'state.error': 'Something went wrong',
  'error.generic': 'Something went wrong. Try again.',
  'button.clearFilters': 'Clear filters',
  'label.direction.ltr': 'LTR',
  'label.direction.rtl': 'RTL',
  'translationReviewDeskTitle': 'Translation review',
  'translationReviewSubtitle':
      '{language} · {covered} of {targets} approved · {missing} missing',
  'translationReviewSelectAllPage': 'Select all · {count} on this page',
  'translationReviewPageLabel': 'Page {page} of {pages}',
  'translationReviewRowsOne': '{count} row',
  'translationReviewRowsMany': '{count} rows',
  'translationReviewEntityAll': 'All types',
  'translationReviewEmptyForState': 'Nothing {state} for {language}',
  'translationReviewOriginMachine': 'Machine',
  'translationReviewOriginManual': 'Manual',
  'translationReviewPanelIdentity': '{entity} · {field} · {index} of {total}',
  'translationReviewBulkApproveEligible': 'Approve {count} eligible',
  'translationReviewBulkSkipped':
      '{skipped} safety-critical items need individual review',
  'translationReviewFilters': 'Filters',
  'translationReviewApply': 'Apply',
  'translationReviewReset': 'Reset',
  'translationReviewSafetyIndividualReview': 'Requires individual review',
  'translationReviewProgressStripTitle': 'Translating {language}',
  'translationReviewJobsQueued': 'Queued',
  'translationReviewJobsRunning': 'Running',
  'translationReviewJobsDone': 'Done',
  'translationReviewJobsFailed': 'Failed',
  'translationReviewFailedBanner': '{count} strings could not be translated',
  'translationReviewFailedReview': 'Review',
  'translationReviewFailedRetryAll': 'Retry all',
  'translationReviewFailedRetryConfirmBody': 'Requeue {count} failed translations? They will be translated again without spending another attempt.',
  'page.translationReview.title': 'Content review',
  'page.translationReview.bulkApprove': 'Approve non-safety',
  'page.translationReview.bulkApproveUi': 'Approve all interface text',
  'page.translationReview.bulkApproveTitle': 'Approve non-safety translations',
  'page.translationReview.bulkApproveBody': 'This approves {count} pending translations for {language}. Safety-critical instructions and specifications are excluded and stay in the manual queue.',
  'page.translationReview.bulkApproveBodyUi': 'This approves {count} pending interface strings for {language} and writes them to the UI catalogs.',
  'page.translationReview.bulkApproveConfirm': 'Approve {count}',
  'page.translationReview.bulkApproveToast': '{count} translations approved.',
  'page.translationReview.bulkApproveToastUi':
      '{count} interface strings approved and written to the catalogs.',
  'page.translationReview.bulkApproveEmpty':
      'There are no pending non-safety translations.',
  'page.translationReview.bulkApproveCount': 'Approve all {count} pending',
  'page.translationReview.bulkApproveCountUi': 'Approve all {count} strings',
  'page.translationReview.bulkApproveCountWithSkipped':
      '{eligible} eligible, {skipped} safety-critical skipped',
  'page.translationReview.bulkApproveCountUiWithSkipped':
      '{eligible} eligible, {skipped} safety-critical skipped',
  'page.translationReview.selectAll': 'Select all',
  'page.translationReview.scope.content': 'Content',
  'page.translationReview.scope.interfaceText': 'Interface text',
  'page.translationReview.scopeHelp': 'Content covers categories, items and templates. Interface text covers menus, buttons and messages.',
  'page.translationReview.generate': 'Generate translations',
  'page.translationReview.generateUi': 'Generate interface text',
  'page.translationReview.generateTitle': 'Generate translations',
  'page.translationReview.generateTitleUi': 'Generate interface text',
  'page.translationReview.generateBody': 'Queue machine translations for {language}? {count} fields will be translated in the background.',
  'page.translationReview.generateBodyUi': 'Queue machine translations for {count} interface strings in {language}? Approved values are written to the UI catalogs.',
  'page.translationReview.generateConfirm': 'Generate {count}',
  'page.translationReview.generateCount': 'Generate {count}',
  'page.translationReview.generateToast': '{count} translations queued. They will appear here when the worker finishes.',
  'page.translationReview.generateToastUi': '{count} interface strings queued. Approve them here to write the UI catalogs.',
  'page.translationReview.generateEmpty':
      'There is nothing to translate for this language.',
  'page.translationReview.progressTitle': 'Translating in the background',
  'page.translationReview.progressCount': '{done} of {total} strings',
  'page.translationReview.progressFailed': '{count} failed',
  'page.translationReview.summaryCoverage':
      '{language} · {translated} of {total} translated · {pending} pending',
  'page.translationReview.summary.pending': 'Pending',
  'page.translationReview.emptyNotTranslatedTitle': 'Not translated yet',
  'page.translationReview.emptyNotTranslatedBody':
      '{count} English strings have no {language} translation.',
  'page.translationReview.pageRange': '{start}–{end} of {total}',
  'page.translationReview.position':
      '{index} of {total} on this page · {scopeTotal} to review',
  'page.translationReview.failedTitle': "Couldn't be translated",
  'page.translationReview.failedTitleCount':
      "{count} strings couldn't be translated",
  'page.translationReview.failedView': "{count} couldn't be translated",
  'page.translationReview.failedEmpty': 'Nothing failed.',
  'page.translationReview.failedRetry': 'Retry translation',
  'page.translationReview.failedRetried': '{count} strings requeued',
  'page.translationReview.failedErrorTruncated': 'The sentence was cut short',
  'page.translationReview.failedErrorNoChange':
      'The provider returned the English text',
  'page.translationReview.failedErrorPlaceholder': 'A placeholder was damaged',
  'page.translationReview.failedErrorRateLimited':
      'The provider was rate limited',
  'page.translationReview.failedErrorOther': 'Translation failed',
  'page.translationReview.language': 'Language',
  'page.translationReview.state': 'State',
  'page.translationReview.filter.pending': 'Pending review',
  'page.translationReview.filter.reviewed': 'Reviewed',
  'page.translationReview.filter.stale': 'Stale',
  'page.translationReview.column.entity': 'Entity',
  'page.translationReview.column.field': 'Field',
  'page.translationReview.column.source': 'Source (English)',
  'page.translationReview.column.machine': 'Machine output',
  'page.translationReview.column.approved': 'Approved translation',
  'page.translationReview.column.provider': 'Provider',
  'page.translationReview.safetyBadge': 'Safety critical',
  'page.translationReview.action.approve': 'Approve',
  'page.translationReview.action.edit': 'Edit',
  'page.translationReview.action.reject': 'Reject',
  'page.translationReview.edit.title': 'Edit translation',
  'page.translationReview.edit.body': 'Translation',
  'page.translationReview.reject.title': 'Reject translation',
  'page.translationReview.reject.note': 'Why is this translation rejected?',
  'page.translationReview.empty.title': 'Nothing in this queue',
  'page.translationReview.empty.body':
      'No translations match this language and state.',
  'page.translationReview.toast.approved': 'Translation approved',
  'page.translationReview.toast.saved': 'Translation saved',
  'page.translationReview.toast.rejected': 'Translation rejected',
  'page.translationReview.approveSelected': 'Approve selected ({count})',
  'page.translationReview.approveSelectedTitle':
      'Approve selected translations',
  'page.translationReview.approveSelectedBody': 'You selected {count} translations for {language}. Safety-critical fields are included because you selected them explicitly.',
  'page.translationReview.approveSelectedBodyUi':
      'Approve {count} selected interface strings for {language}?',
  'page.translationReview.approveSelectedConfirm': 'Approve {count}',
  'page.translationReview.approveSelectedToast':
      '{count} translations approved.',
  'shortcut.approve': 'A approve',
  'shortcut.reject': 'R reject',
  'shortcut.edit': 'E edit',
  'shortcut.move': 'J/K move',
};

final List<PlatformLanguage> w7bLanguages = <PlatformLanguage>[
  PlatformLanguage.fromJson(const <String, dynamic>{
    'code': 'en',
    'nativeName': 'English',
    'direction': 'LTR',
    'status': 'LIVE',
    'active': true,
    'isDefault': true,
  }),
  PlatformLanguage.fromJson(const <String, dynamic>{
    'code': 'ar',
    'nativeName': 'العربية',
    'direction': 'RTL',
    'status': 'LIVE',
    'active': true,
    'isDefault': false,
  }),
  PlatformLanguage.fromJson(const <String, dynamic>{
    'code': 'es',
    'nativeName': 'Español',
    'direction': 'LTR',
    'status': 'LIVE',
    'active': true,
    'isDefault': false,
  }),
];

typedef ReviewCall = ({
  String lang,
  String? state,
  String? entityType,
  int page,
  int size,
});
typedef ActionCall = ({
  String entityType,
  String entityId,
  String field,
  String lang,
  String action,
  String? body,
  String? note,
});
typedef BulkCall = ({String lang, bool dryRun, List<String>? entityTypes});

class RecordingTranslationReviewApi implements PlatformConfigApi {
  RecordingTranslationReviewApi({List<TranslationReviewItem>? items})
    : universe = items ?? fixtureTranslationReviewItems;

  List<TranslationReviewItem> universe;
  bool queueError = false;
  bool clampSummary = false;
  bool jobsVariant = false;
  bool failedOnlyVariant = false;
  bool retryError = false;
  Map<String, int>? summaryStatesOverride;
  int? summaryTargetsOverride;
  int? summarySafetyPendingOverride;
  int backfillEnqueued = 3;
  List<FailedTranslationJob> failedJobs = fixtureFailedTranslationJobs;

  final List<ReviewCall> reviewCalls = <ReviewCall>[];
  final List<ActionCall> actionCalls = <ActionCall>[];
  final List<BulkCall> bulkCalls = <BulkCall>[];
  final List<({String lang, List<String> ids})> approveSelectedCalls =
      <({String lang, List<String> ids})>[];
  final List<BulkCall> backfillCalls = <BulkCall>[];
  final List<String> failedJobsCalls = <String>[];
  final List<String> retryCalls = <String>[];
  int languagesCalls = 0;

  TranslationReviewItem _copy(TranslationReviewItem item, {String? lang}) =>
      TranslationReviewItem(
        entityType: item.entityType,
        entityId: item.entityId,
        field: item.field,
        lang: lang ?? item.lang,
        body: item.body,
        origin: item.origin,
        status: item.status,
        provider: item.provider,
        sourceText: item.sourceText,
        safetyCritical: item.safetyCritical,
        reviewNote: item.reviewNote,
      );

  bool _inScope(String itemEntityType, String? entityType) {
    if (entityType == null || entityType.isEmpty) return true;
    if (entityType == contentScopeType) {
      return itemEntityType != interfaceTextScopeType;
    }
    return itemEntityType == entityType;
  }

  @override
  Future<List<PlatformLanguage>> contentLanguages() async {
    languagesCalls++;
    return w7bLanguages;
  }

  @override
  Future<List<PlatformLanguage>> i18nLanguages() async => w7bLanguages;

  @override
  Future<List<TranslationReviewItem>> contentReview({
    required String lang,
    String? state,
    String? entityType,
    int page = 0,
    int size = 50,
  }) async {
    reviewCalls.add((
      lang: lang,
      state: state,
      entityType: entityType,
      page: page,
      size: size,
    ));
    if (queueError) throw StateError('queue boom');
    final filtered = universe
        .where(
          (item) =>
              (state == null || item.status == state) &&
              _inScope(item.entityType, entityType),
        )
        .toList(growable: false);
    final start = page * size;
    if (start >= filtered.length) return const <TranslationReviewItem>[];
    final end = start + size > filtered.length ? filtered.length : start + size;
    return <TranslationReviewItem>[
      for (final item in filtered.sublist(start, end)) _copy(item, lang: lang),
    ];
  }

  @override
  Future<TranslationReviewSummary> contentReviewSummary(
    String lang, {
    String? entityType,
  }) async {
    if (clampSummary) {
      return TranslationReviewSummary(
        lang: lang,
        states: const <String, int>{
          TranslationReviewState.pending: 2,
          TranslationReviewState.reviewed: 500,
        },
        safetyCriticalPendingReview: 1,
        safetyCriticalBlocked: 0,
        jobs: const TranslationJobProgress.empty(),
        targets: summaryTargetsOverride ?? 420,
      );
    }
    final base = fixtureTranslationReviewSummary;
    return TranslationReviewSummary(
      lang: lang,
      states: summaryStatesOverride ?? base.states,
      safetyCriticalPendingReview:
          summarySafetyPendingOverride ?? base.safetyCriticalPendingReview,
      safetyCriticalBlocked: base.safetyCriticalBlocked,
      jobs: jobsVariant
          ? fixtureTranslationReviewSummaryWithJobs.jobs
          : failedOnlyVariant
          ? const TranslationJobProgress(
              pending: 0,
              running: 0,
              done: 40,
              failed: 3,
            )
          : base.jobs,
      targets: summaryTargetsOverride ?? base.targets,
    );
  }

  @override
  Future<TranslationReviewItem> reviewContent({
    required String entityType,
    required String entityId,
    required String field,
    required String lang,
    required String action,
    String? body,
    String? note,
  }) async {
    actionCalls.add((
      entityType: entityType,
      entityId: entityId,
      field: field,
      lang: lang,
      action: action,
      body: body,
      note: note,
    ));
    TranslationReviewItem? found;
    for (final item in universe) {
      if (item.entityType == entityType &&
          item.entityId == entityId &&
          item.field == field) {
        found = item;
        break;
      }
    }
    final base =
        found ??
        TranslationReviewItem(
          entityType: entityType,
          entityId: entityId,
          field: field,
          lang: lang,
          body: body ?? '',
          origin: 'MACHINE',
          status: TranslationReviewState.pending,
          provider: '',
          sourceText: '',
          safetyCritical: false,
          reviewNote: '',
        );
    return TranslationReviewItem(
      entityType: base.entityType,
      entityId: base.entityId,
      field: base.field,
      lang: lang,
      body: action == TranslationReviewAction.edit
          ? (body ?? base.body)
          : base.body,
      origin: base.origin,
      status: action == TranslationReviewAction.approve
          ? TranslationReviewState.reviewed
          : action == TranslationReviewAction.reject
          ? TranslationReviewState.stale
          : base.status,
      provider: base.provider,
      sourceText: base.sourceText,
      safetyCritical: base.safetyCritical,
      reviewNote: action == TranslationReviewAction.reject
          ? (note ?? '')
          : base.reviewNote,
    );
  }

  @override
  Future<BulkApproveResult> bulkApproveContent({
    required String lang,
    bool dryRun = false,
    List<String>? entityTypes,
  }) async {
    bulkCalls.add((
      lang: lang,
      dryRun: dryRun,
      entityTypes: entityTypes == null ? null : List<String>.from(entityTypes),
    ));
    final approved = universe
        .where(
          (item) =>
              item.status == TranslationReviewState.pending &&
              !item.safetyCritical &&
              (entityTypes == null || entityTypes.contains(item.entityType)),
        )
        .length;
    return BulkApproveResult(approved: approved, lang: lang, dryRun: dryRun);
  }

  @override
  Future<BulkApproveResult> approveSelectedContent({
    required String lang,
    required List<TranslationReviewItem> items,
  }) async {
    approveSelectedCalls.add((
      lang: lang,
      ids: <String>[for (final item in items) item.id],
    ));
    return BulkApproveResult(approved: items.length, lang: lang, dryRun: false);
  }

  @override
  Future<ContentBackfillResult> backfillContent({
    required String lang,
    bool dryRun = false,
    List<String>? entityTypes,
  }) async {
    backfillCalls.add((
      lang: lang,
      dryRun: dryRun,
      entityTypes: entityTypes == null ? null : List<String>.from(entityTypes),
    ));
    return ContentBackfillResult(enqueued: backfillEnqueued, skipped: 0);
  }

  @override
  Future<List<FailedTranslationJob>> contentFailedJobs({
    required String lang,
    String? entityType,
  }) async {
    failedJobsCalls.add(lang);
    return failedJobs;
  }

  @override
  Future<int> retryFailedJobs({
    required String lang,
    String? entityType,
  }) async {
    retryCalls.add(lang);
    if (retryError) {
      throw const AppFailure(
        code: 'PROVIDER_RATE_LIMITED',
        messageKey: 'page.translationReview.failedErrorRateLimited',
        statusCode: 502,
      );
    }
    return failedJobs.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

List<Override> w7bOverrides({
  RecordingTranslationReviewApi? api,
  List<Override> extra = const <Override>[],
  Map<String, String>? messages,
}) {
  return platformBaseOverrides(
    messages: messages ?? w7bTestMessages,
    extra: <Override>[
      platformConfigApiProvider.overrideWithValue(
        api ?? RecordingTranslationReviewApi(),
      ),
      ...extra,
    ],
  );
}

Future<void> _pumpDesk(
  WidgetTester tester, {
  RecordingTranslationReviewApi? api,
  Size size = const Size(1440, 900),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  List<Override> extra = const <Override>[],
  String? initialLanguage = 'ar',
  String? initialScope,
  String? initialState,
  String? initialEntity,
  String? initialPage,
  String? initialItem,
}) {
  return pumpShot(
    tester,
    size: size,
    locale: locale,
    textScale: textScale,
    messages: w7bTestMessages,
    overrides: w7bOverrides(api: api, extra: extra),
    child: TranslationReviewPage(
      initialLanguage: initialLanguage,
      initialScope: initialScope,
      initialState: initialState,
      initialEntity: initialEntity,
      initialPage: initialPage,
      initialItem: initialItem,
    ),
  );
}

Future<GoRouter> _pumpDeskRouter(
  WidgetTester tester, {
  required RecordingTranslationReviewApi api,
  required String initialUri,
  Size size = const Size(1440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final router = GoRouter(
    initialLocation: initialUri,
    routes: <RouteBase>[
      GoRoute(
        path: '/configuration/translations',
        builder: (context, state) => TranslationReviewPage(
          initialLanguage: state.uri.queryParameters['lang'],
          initialScope: state.uri.queryParameters['scope'],
          initialState: state.uri.queryParameters['state'],
          initialEntity: state.uri.queryParameters['entity'],
          initialPage: state.uri.queryParameters['page'],
          initialItem: state.uri.queryParameters['item'],
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: w7bOverrides(api: api),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(w7bTestMessages),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: platformTheme(),
          routerConfig: router,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const <Locale>[
            Locale('en'),
            Locale('ar'),
            Locale('es'),
            Locale('fr'),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

String _uri(GoRouter router) =>
    router.routeInformationProvider.value.uri.toString();

/// Advances fake time past the sheet animation without pumpAndSettle: the
/// header actions keep their busy spinner spinning behind the confirm sheet,
/// so the tree never goes idle while the sheet is open.
Future<void> _pumpSheetFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump(const Duration(milliseconds: 350));
}

Finder _scopeTab(String label) => find.descendant(
  of: find.byType(PtTabBar<ReviewScope>),
  matching: find.text(label),
);

void main() {
  testWidgets('deep link ?lang=ar&scope=ui lands on Interface text in Arabic', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDeskRouter(
      tester,
      api: api,
      initialUri: '/configuration/translations?lang=ar&scope=ui',
    );

    expect(find.text('Translation review'), findsOneWidget);
    expect(find.text('العربية'), findsWidgets);
    expect(find.text('Workshops'), findsWidgets);
    expect(find.text('الورش'), findsOneWidget);
    expect(api.reviewCalls.last.lang, 'ar');
    expect(api.reviewCalls.last.entityType, interfaceTextScopeType);
    expect(_scopeTab('Interface text'), findsOneWidget);
  });

  testWidgets('changing language, scope, state and page rewrites the URL', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    final router = await _pumpDeskRouter(
      tester,
      api: api,
      initialUri: '/configuration/translations?lang=ar',
    );
    expect(_uri(router), contains('lang=ar'));

    await tester.tap(
      find.byKey(const Key('translation-review-language-select')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-option-es')));
    await tester.pumpAndSettle();
    expect(_uri(router), contains('lang=es'));

    await tester.tap(_scopeTab('Interface text'));
    await tester.pumpAndSettle();
    expect(_uri(router), contains('scope=ui'));

    // Back to content scope via the tab, then Reviewed state + next page.
    await tester.tap(_scopeTab('Content'));
    await tester.pumpAndSettle();
    expect(_uri(router), isNot(contains('scope=')));

    await tester.tap(
      find.byKey(const Key('translation-review-filter-REVIEWED')),
    );
    await tester.pumpAndSettle();
    expect(_uri(router), contains('state=REVIEWED'));
    expect(api.reviewCalls.last.state, TranslationReviewState.reviewed);

    await tester.tap(find.byKey(const Key('translation-review-page-next')));
    await tester.pumpAndSettle();
    expect(_uri(router), contains('page=1'));
    // The fake universe has no second reviewed page, so the desk shows its
    // per-filter empty state (the URL still carries page=1).
    expect(find.textContaining('Nothing Reviewed'), findsOneWidget);
  });

  testWidgets('external URL delivery (back/forward) restores previous state', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    final router = await _pumpDeskRouter(
      tester,
      api: api,
      initialUri: '/configuration/translations?lang=ar&scope=ui',
    );
    expect(find.text('Workshops'), findsWidgets);

    await tester.tap(
      find.byKey(const Key('translation-review-language-select')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-option-es')));
    await tester.pumpAndSettle();
    expect(_uri(router), contains('lang=es'));

    router.go('/configuration/translations?lang=ar&scope=ui');
    await tester.pumpAndSettle();
    expect(find.text('العربية'), findsWidgets);
    expect(find.text('Workshops'), findsWidgets);
    expect(_uri(router), contains('lang=ar'));

    router.go('/configuration/translations?lang=es&state=REVIEWED');
    await tester.pumpAndSettle();
    expect(find.text('Tyre pressure placard check'), findsWidgets);
    expect(_uri(router), contains('state=REVIEWED'));
    expect(api.reviewCalls.last.state, TranslationReviewState.reviewed);
  });

  testWidgets(
    'unknown lang/scope/state/entity/page fall back to served defaults',
    (tester) async {
      final api = RecordingTranslationReviewApi();
      final router = await _pumpDeskRouter(
        tester,
        api: api,
        initialUri: '/configuration/translations?lang=xx&scope=bogus&state=NOPE&entity=BOGUS&page=-3',
      );
      // Desk still shows real content-scope pending rows, never an empty queue.
      expect(find.text('Engine oil leak check'), findsWidgets);
      expect(api.reviewCalls.last.lang, isNot('xx'));
      expect(api.reviewCalls.last.entityType, contentScopeType);
      expect(api.reviewCalls.last.state, TranslationReviewState.pending);
      expect(_uri(router), contains('lang=${api.reviewCalls.last.lang}'));
      expect(_uri(router), isNot(contains('scope=bogus')));
      expect(_uri(router), isNot(contains('state=NOPE')));
      expect(
        find.byKey(const Key('translation-review-clear-filters')),
        findsNothing,
      );
    },
  );

  testWidgets('subtitle is clamped and chips carry live counts', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api);
    expect(find.textContaining('417 of 420 approved'), findsOneWidget);
    expect(find.textContaining('3 missing'), findsOneWidget);
    expect(find.text('Pending review · 4'), findsOneWidget);
    expect(find.text('Reviewed · 410'), findsOneWidget);

    const summary = TranslationReviewSummary(
      lang: 'ar',
      states: <String, int>{TranslationReviewState.reviewed: 500},
      safetyCriticalPendingReview: 0,
      safetyCriticalBlocked: 0,
      jobs: TranslationJobProgress.empty(),
      targets: 420,
    );
    expect(summary.covered, 420);
    expect(summary.covered, lessThanOrEqualTo(summary.targets));
    expect(summary.missing, 0);

    final clampApi = RecordingTranslationReviewApi()..clampSummary = true;
    await _pumpDesk(tester, api: clampApi);
    expect(find.textContaining('420 of 420 approved'), findsOneWidget);
    expect(find.textContaining('0 missing'), findsOneWidget);
  });

  testWidgets('coverage subtitle is a live region and announces once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api);
    final probe = LiveRegionProbe(tester)..start();

    final subtitle = tester.getSemantics(
      find.byKey(const Key('translation-review-coverage')),
    );
    expect(
      subtitle.getSemanticsData().flagsCollection.isLiveRegion,
      isTrue,
      reason: 'translation coverage must be a live region',
    );
    expect(subtitle.label, contains('417 of 420 approved'));
    expect(probe.plainLabels(), isNot(contains(subtitle.label)));

    api.summaryTargetsOverride = 51;
    ProviderScope.containerOf(
      tester.element(find.byType(TranslationReviewPage)),
    ).invalidate(translationReviewSummaryProvider);
    await tester.pumpAndSettle();

    final announced = probe.take();
    expect(announced, hasLength(1));
    expect(announced.single, contains('of 51'));
    handle.dispose();
  });

  testWidgets('approve sends APPROVE and advances to the next row', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api);
    expect(find.text('Engine oil leak check'), findsWidgets);

    await tester.tap(find.byKey(const Key('translation-review-approve')));
    await tester.pumpAndSettle();

    expect(api.actionCalls.length, 1);
    expect(api.actionCalls.single.action, TranslationReviewAction.approve);
    expect(api.actionCalls.single.entityId, 'item-1');
    expect(api.actionCalls.single.field, 'label');
    expect(find.text('Translation approved'), findsOneWidget);
    // Panel advanced to the long-source pending row.
    expect(find.textContaining('Inspect the front brake pads'), findsWidgets);
  });

  testWidgets('edit sends EDIT with the trimmed body', (tester) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api);

    await tester.tap(find.byKey(const Key('translation-review-edit')));
    await tester.pumpAndSettle();
    expect(find.text('Edit translation'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('translation-review-edit-body')),
      '  Edited Arabic body  ',
    );
    await tester.tap(find.byKey(const Key('translation-review-dialog-save')));
    await tester.pumpAndSettle();

    expect(api.actionCalls.length, 1);
    expect(api.actionCalls.single.action, TranslationReviewAction.edit);
    expect(api.actionCalls.single.body, 'Edited Arabic body');
    expect(find.text('Translation saved'), findsOneWidget);
  });

  testWidgets('reject requires a note and sends REJECT with the trimmed note', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api);

    await tester.tap(find.byKey(const Key('translation-review-reject')));
    await tester.pumpAndSettle();
    expect(find.text('Reject translation'), findsOneWidget);

    final save = tester.widget<PtButton>(
      find.byKey(const Key('translation-review-dialog-save')),
    );
    expect(save.onPressed, isNull);
    await tester.tap(find.byKey(const Key('translation-review-dialog-save')));
    await tester.pumpAndSettle();
    expect(api.actionCalls, isEmpty);

    await tester.enterText(
      find.byKey(const Key('translation-review-reject-note')),
      '  Wrong term  ',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('translation-review-dialog-save')));
    await tester.pumpAndSettle();

    expect(api.actionCalls.length, 1);
    expect(api.actionCalls.single.action, TranslationReviewAction.reject);
    expect(api.actionCalls.single.note, 'Wrong term');
    expect(find.text('Translation rejected'), findsOneWidget);
  });

  testWidgets(
    'bulk approve dry-runs, confirms in sheet, and excludes safety rows',
    (tester) async {
      final api = RecordingTranslationReviewApi();
      await _pumpDesk(tester, api: api);
      expect(find.text('Approve 2 eligible'), findsOneWidget);
      expect(
        find.text('2 safety-critical items need individual review'),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('translation-review-bulk-approve')),
      );
      await _pumpSheetFrames(tester);
      expect(api.bulkCalls.length, 1);
      expect(api.bulkCalls.single.dryRun, isTrue);
      expect(api.bulkCalls.single.entityTypes, contains('ITEM'));
      expect(find.textContaining('approves 2 pending'), findsOneWidget);
      expect(
        find.textContaining('safety-critical items need individual review'),
        findsWidgets,
      );

      await tester.tap(
        find.byKey(const Key('translation-review-bulk-approve-confirm')),
      );
      await tester.pumpAndSettle();
      expect(api.bulkCalls.length, 2);
      expect(api.bulkCalls.last.dryRun, isFalse);
      expect(find.text('2 translations approved.'), findsOneWidget);
    },
  );

  testWidgets('approve-selected sends exactly the checked ids', (tester) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api);

    Future<void> checkRow(String id) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(Key('translation-review-row-$id')),
          matching: find.byType(Checkbox),
        ),
      );
      await tester.pumpAndSettle();
    }

    await checkRow('ITEM/item-2/instruction/ar');
    await checkRow('CATEGORY/cat-1/nameEn/ar');
    expect(find.text('Approve selected (2)'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('translation-review-approve-selected')),
    );
    await _pumpSheetFrames(tester);
    expect(find.text('Approve selected translations'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('translation-review-approve-selected-confirm')),
    );
    await tester.pumpAndSettle();

    expect(api.approveSelectedCalls.length, 1);
    expect(api.approveSelectedCalls.single.ids, <String>[
      'ITEM/item-2/instruction/ar',
      'CATEGORY/cat-1/nameEn/ar',
    ]);
    expect(find.text('2 translations approved.'), findsOneWidget);
  });

  testWidgets(
    'reviewed rows hide Approve/Reject; stale rows keep all actions',
    (tester) async {
      final api = RecordingTranslationReviewApi();
      await _pumpDesk(tester, api: api, initialState: 'REVIEWED');
      expect(find.text('Tyre pressure placard check'), findsWidgets);
      expect(find.text('Checked against source terminology'), findsOneWidget);
      expect(find.byKey(const Key('translation-review-approve')), findsNothing);
      expect(find.byKey(const Key('translation-review-reject')), findsNothing);
      // Legacy rule preserved: Edit stays available on reviewed rows.
      expect(find.byKey(const Key('translation-review-edit')), findsOneWidget);

      await _pumpDesk(tester, api: api, initialState: 'STALE');
      expect(find.text('Brake fluid condition check'), findsWidgets);
      expect(
        find.byKey(const Key('translation-review-approve')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('translation-review-reject')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('translation-review-edit')), findsOneWidget);
    },
  );

  testWidgets('entity filter restricts the queue and clear-filters resets it', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api);
    expect(find.text('Engine & Drivetrain'), findsWidgets);

    await tester.tap(find.byKey(const Key('translation-review-entity-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-option-ITEM')));
    await tester.pumpAndSettle();

    expect(api.reviewCalls.last.entityType, 'ITEM');
    expect(find.text('Engine & Drivetrain'), findsNothing);
    expect(
      find.byKey(const Key('translation-review-clear-filters')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('translation-review-clear-filters')));
    await tester.pumpAndSettle();
    expect(api.reviewCalls.last.entityType, contentScopeType);
    expect(find.text('Engine & Drivetrain'), findsWidgets);
    expect(
      find.byKey(const Key('translation-review-clear-filters')),
      findsNothing,
    );
  });

  testWidgets('scope switch resets the state filter to pending', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api, initialState: 'REVIEWED');
    expect(api.reviewCalls.last.state, TranslationReviewState.reviewed);

    await tester.tap(_scopeTab('Interface text'));
    await tester.pumpAndSettle();
    expect(api.reviewCalls.last.state, TranslationReviewState.pending);
    expect(api.reviewCalls.last.entityType, interfaceTextScopeType);
  });

  testWidgets('pagination boundaries disable prev/next at the ends', (
    tester,
  ) async {
    final generated = <TranslationReviewItem>[
      for (var i = 1; i <= 51; i++)
        TranslationReviewItem.fromJson(<String, dynamic>{
          'entityType': 'ITEM',
          'entityId': 'item-gen-$i',
          'field': 'label',
          'lang': 'ar',
          'body': 'نص مولد',
          'origin': 'MACHINE',
          'status': 'PENDING_REVIEW',
          'provider': 'GEMINI',
          'sourceText': 'Generated source $i',
          'safetyCritical': false,
          'reviewNote': '',
        }),
    ];
    final api = RecordingTranslationReviewApi(items: generated)
      ..summaryStatesOverride = const <String, int>{
        TranslationReviewState.pending: 51,
      }
      ..summaryTargetsOverride = 51
      ..summarySafetyPendingOverride = 0;
    await _pumpDesk(tester, api: api);

    expect(find.text('Page 1 of 2 · 51 rows'), findsOneWidget);
    var prev = tester.widget<PtIconButton>(
      find.byKey(const Key('translation-review-page-prev')),
    );
    var next = tester.widget<PtIconButton>(
      find.byKey(const Key('translation-review-page-next')),
    );
    expect(prev.onPressed, isNull);
    expect(next.onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('translation-review-page-next')));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 2 · 51 rows'), findsOneWidget);
    expect(find.text('Generated source 51'), findsWidgets);
    prev = tester.widget<PtIconButton>(
      find.byKey(const Key('translation-review-page-prev')),
    );
    next = tester.widget<PtIconButton>(
      find.byKey(const Key('translation-review-page-next')),
    );
    expect(prev.onPressed, isNotNull);
    expect(next.onPressed, isNull);
  });

  testWidgets('generate dry-runs, confirms, then enqueues translations', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api);
    expect(find.text('Generate 3'), findsWidgets);

    await tester.tap(find.byKey(const Key('translation-review-generate')));
    await _pumpSheetFrames(tester);
    expect(api.backfillCalls.length, 1);
    expect(api.backfillCalls.single.dryRun, isTrue);
    expect(find.textContaining('3 fields will be translated'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('translation-review-generate-confirm')),
    );
    await tester.pumpAndSettle();
    expect(api.backfillCalls.length, 2);
    expect(api.backfillCalls.last.dryRun, isFalse);
    expect(find.textContaining('3 translations queued'), findsOneWidget);

    // Flush the delayed refresh scheduled by the generate flow.
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
  });

  testWidgets('failed-jobs banner opens the sheet and retry confirms once', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi()..failedOnlyVariant = true;
    await _pumpDesk(tester, api: api);

    expect(
      find.byKey(const Key('translation-review-failed-banner')),
      findsOneWidget,
    );
    expect(find.text('3 strings could not be translated'), findsOneWidget);

    await tester.tap(find.byKey(const Key('translation-review-failed')));
    await tester.pumpAndSettle();
    expect(find.text('Mirror adjustment check'), findsOneWidget);
    expect(find.text('Rotate the steering wheel lock to lock'), findsOneWidget);
    expect(find.textContaining('The sentence was cut short'), findsOneWidget);
    expect(
      find.textContaining('The provider returned the English text'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('failed-jobs-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Retry all'), findsWidgets);
    expect(api.retryCalls, isEmpty);

    await tester.tap(find.byKey(const Key('failed-jobs-retry-confirm')));
    await tester.pumpAndSettle();
    expect(api.retryCalls.length, 1);
    expect(find.text('3 strings requeued'), findsOneWidget);
  });

  testWidgets('failed jobs list failure shows PtError and retry reloads', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi()..failedOnlyVariant = true;
    var calls = 0;
    await _pumpDesk(
      tester,
      api: api,
      extra: <Override>[
        failedTranslationJobsProvider.overrideWith((ref, key) async {
          calls++;
          if (calls == 1) throw StateError('offline');
          return fixtureFailedTranslationJobs;
        }),
      ],
    );

    await tester.tap(find.byKey(const Key('translation-review-failed')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('translation-review-failed-jobs-error')),
      findsOneWidget,
    );

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Mirror adjustment check'), findsOneWidget);
  });

  testWidgets('failed retry error keeps the sheet open and selection intact', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi()
      ..failedOnlyVariant = true
      ..retryError = true;
    await _pumpDesk(tester, api: api);

    await tester.tap(
      find.descendant(
        of: find.byKey(
          const Key('translation-review-row-ITEM/item-2/instruction/ar'),
        ),
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Approve selected (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('translation-review-failed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('failed-jobs-retry')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('failed-jobs-retry-confirm')));
    await tester.pumpAndSettle();

    expect(api.retryCalls.length, 1);
    // Sheet stays open with the mapped error and the jobs still listed.
    expect(find.byKey(const Key('failed-jobs-retry')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PtSheet),
        matching: find.text('The provider was rate limited'),
      ),
      findsOneWidget,
    );
    expect(find.text('Mirror adjustment check'), findsOneWidget);

    await tester.tap(find.byKey(const Key('failed-jobs-close')));
    await tester.pumpAndSettle();
    expect(find.text('Approve selected (1)'), findsOneWidget);
  });

  testWidgets('phone row tap opens the panel sheet and approve closes it', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi();
    await _pumpDesk(tester, api: api, size: const Size(390, 844));

    expect(find.byType(PtFloatingAction), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(
        const Key('translation-review-row-ITEM/item-2/instruction/ar'),
      ),
    );
    await tester.tap(
      find.byKey(
        const Key('translation-review-row-ITEM/item-2/instruction/ar'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('translation-review-panel-close')),
      findsOneWidget,
    );
    // Sheet title is the panel identity line (and it appears only there).
    expect(find.text('Item · Instruction · 2 of 4'), findsOneWidget);
    expect(find.byKey(const Key('translation-review-approve')), findsOneWidget);

    await tester.tap(find.byKey(const Key('translation-review-approve')));
    await tester.pumpAndSettle();
    expect(api.actionCalls.single.action, TranslationReviewAction.approve);
    expect(api.actionCalls.single.entityId, 'item-2');
    expect(
      find.byKey(const Key('translation-review-panel-close')),
      findsNothing,
    );
  });

  testWidgets(
    'safety rows have no checkbox, select-all skips them, panel still approves',
    (tester) async {
      final api = RecordingTranslationReviewApi();
      await _pumpDesk(tester, api: api);

      for (final safetyId in <String>[
        'ITEM/item-1/label/ar',
        'ITEM/item-3/label/ar',
      ]) {
        expect(
          find.descendant(
            of: find.byKey(Key('translation-review-row-$safetyId')),
            matching: find.byType(Checkbox),
          ),
          findsNothing,
          reason: 'Safety row $safetyId must not be bulk-selectable',
        );
      }
      // The panel explains the missing checkbox for the selected safety row.
      expect(find.text('Requires individual review'), findsOneWidget);

      await tester.tap(find.byKey(const Key('translation-review-select-all')));
      await tester.pumpAndSettle();
      expect(find.text('Approve selected (2)'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('translation-review-approve-selected')),
      );
      await _pumpSheetFrames(tester);
      await tester.tap(
        find.byKey(const Key('translation-review-approve-selected-confirm')),
      );
      await tester.pumpAndSettle();

      expect(api.approveSelectedCalls.single.ids, <String>[
        'ITEM/item-2/instruction/ar',
        'CATEGORY/cat-1/nameEn/ar',
      ]);

      // Safety rows stay individually approvable from the panel. Dismiss the
      // approve-selected toast first so it cannot cover the panel footer.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('translation-review-row-ITEM/item-1/label/ar')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('translation-review-approve')));
      await tester.pumpAndSettle();
      expect(api.actionCalls.last.action, TranslationReviewAction.approve);
      expect(api.actionCalls.last.entityId, 'item-1');
    },
  );

  testWidgets('jobs strip shows four counters while active and hides at zero', (
    tester,
  ) async {
    final api = RecordingTranslationReviewApi()..jobsVariant = true;
    await _pumpDesk(tester, api: api);

    final strip = find.byKey(const Key('translation-review-progress'));
    expect(strip, findsOneWidget);
    expect(
      find.descendant(of: strip, matching: find.textContaining('Translating')),
      findsOneWidget,
    );
    for (final entry in <String, String>{
      'Queued': '5',
      'Running': '2',
      'Done': '40',
      'Failed': '3',
    }.entries) {
      expect(
        find.descendant(of: strip, matching: find.text(entry.key)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: strip, matching: find.text(entry.value)),
        findsOneWidget,
      );
    }

    await _pumpDesk(tester, api: RecordingTranslationReviewApi());
    expect(strip, findsNothing);
  });

  testWidgets('queue scroll offset is stable across polls finishing jobs', (
    tester,
  ) async {
    // A tall queue (51 rows) so the scrolled offset stays well inside the
    // scroll extent both with and without the strip.
    final generated = <TranslationReviewItem>[
      for (var i = 1; i <= 51; i++)
        TranslationReviewItem.fromJson(<String, dynamic>{
          'entityType': 'ITEM',
          'entityId': 'item-gen-$i',
          'field': 'label',
          'lang': 'ar',
          'body': 'نص مولد',
          'origin': 'MACHINE',
          'status': 'PENDING_REVIEW',
          'provider': 'GEMINI',
          'sourceText': 'Generated source $i',
          'safetyCritical': false,
          'reviewNote': '',
        }),
    ];
    final api = RecordingTranslationReviewApi(items: generated)
      ..jobsVariant = true
      ..summaryStatesOverride = const <String, int>{
        TranslationReviewState.pending: 51,
      }
      ..summaryTargetsOverride = 51
      ..summarySafetyPendingOverride = 0;
    await _pumpDesk(tester, api: api);

    final queueScrollable = find.descendant(
      of: find.byKey(const Key('translation-review-queue')),
      matching: find.byType(Scrollable),
    );
    double pixels() =>
        tester.state<ScrollableState>(queueScrollable).position.pixels;

    await tester.drag(
      find.descendant(
        of: find.byKey(const Key('translation-review-queue')),
        matching: find.byType(ListView),
      ),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    final before = pixels();
    expect(before, greaterThan(0));

    // A poll while jobs are still active must not move the queue.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('translation-review-progress')),
      findsOneWidget,
    );
    expect(pixels(), closeTo(before, 1));

    // The poll that finishes the jobs hides the strip (one shift) but the
    // scroll offset itself does not jump.
    api.jobsVariant = false;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('translation-review-progress')), findsNothing);
    expect(pixels(), closeTo(before, 1));
  });

  testWidgets(
    'panel identity header appears once and provider pills are neutral',
    (tester) async {
      final api = RecordingTranslationReviewApi();
      await _pumpDesk(tester, api: api);

      expect(find.text('Item · Label · 1 of 4'), findsOneWidget);
      expect(find.text('1 of 4 on this page · 4 to review'), findsNothing);

      // Panel header order: identity line first, then the status/safety/
      // origin pills, then the "Requires individual review" line.
      final panel = find.byKey(const Key('translation-review-panel'));
      double topOf(Finder finder) => tester.getTopLeft(finder).dy;
      final identityTop = topOf(
        find.descendant(
          of: panel,
          matching: find.text('Item · Label · 1 of 4'),
        ),
      );
      final pillTop = topOf(
        find.descendant(of: panel, matching: find.text('Pending review')),
      );
      final reasonTop = topOf(
        find.descendant(
          of: panel,
          matching: find.text('Requires individual review'),
        ),
      );
      expect(identityTop, lessThan(pillTop));
      expect(pillTop, lessThan(reasonTop));

      final pills = tester
          .widgetList<PtPill>(find.byType(PtPill))
          .toList(growable: false);
      final providerPill = pills.firstWhere(
        (pill) => pill.label.startsWith('Provider'),
      );
      expect(providerPill.tone, PtTone.neutral);
      final originPill = pills.firstWhere((pill) => pill.label == 'Machine');
      expect(originPill.tone, PtTone.neutral);
    },
  );

  testWidgets(
    'phone filters sheet stages language + entity; chips scroll on the page',
    (tester) async {
      final api = RecordingTranslationReviewApi();
      await _pumpDesk(tester, api: api, size: const Size(390, 844));

      // Collapsed phone layout: no inline pickers, no scope help, first row
      // above the fold.
      expect(
        find.byKey(const Key('translation-review-language-select')),
        findsNothing,
      );
      expect(find.textContaining('Content covers categories'), findsNothing);
      final firstRow = tester.getRect(
        find.byKey(const Key('translation-review-row-ITEM/item-1/label/ar')),
      );
      expect(firstRow.top, lessThan(620));

      await tester.tap(
        find.byKey(const Key('translation-review-filters-button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(PtSheet),
          matching: find.text('Filters'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('translation-review-language-select')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picker-option-es')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('translation-review-entity-select')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picker-option-ITEM')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('translation-review-filters-apply')),
      );
      await tester.pumpAndSettle();

      expect(api.reviewCalls.last.lang, 'es');
      expect(api.reviewCalls.last.entityType, 'ITEM');

      // Badge counts the active entity filter on the Filters button.
      expect(
        find.descendant(
          of: find.byKey(const Key('translation-review-filters-button')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      // Chips stay on the page in a horizontally scrolling row.
      await tester.ensureVisible(
        find.byKey(const Key('translation-review-filter-STALE')),
      );
      await tester.tap(
        find.byKey(const Key('translation-review-filter-STALE')),
      );
      await tester.pumpAndSettle();
      expect(api.reviewCalls.last.state, TranslationReviewState.stale);
    },
  );

  testWidgets(
    'at 390x844 textScale 2.0 nothing overflows and no action label is ellipsized',
    (tester) async {
      final api = RecordingTranslationReviewApi();
      await _pumpDesk(
        tester,
        api: api,
        size: const Size(390, 844),
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);

      final buttons = tester
          .widgetList<PtButton>(find.byType(PtButton))
          .toList();
      expect(buttons, isNotEmpty);
      for (final button in buttons) {
        final textFinder = find.descendant(
          of: find.byWidget(button),
          matching: find.byType(Text),
        );
        final textWidget = tester.widget<Text>(textFinder.first);
        final textBox = tester.renderObject<RenderBox>(textFinder.first);
        final painter = TextPainter(
          text: TextSpan(text: textWidget.data, style: textWidget.style),
          textDirection: TextDirection.ltr,
          textScaler: const TextScaler.linear(2.0),
          maxLines: 1,
        )..layout();
        expect(
          painter.width,
          lessThanOrEqualTo(textBox.size.width + 0.5),
          reason: 'Action label "${textWidget.data}" was ellipsized at 200%',
        );
      }

      await _pumpDesk(
        tester,
        api: api,
        size: const Size(390, 844),
        locale: const Locale('ar'),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
