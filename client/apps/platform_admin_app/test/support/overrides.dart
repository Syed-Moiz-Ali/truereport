import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_models.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_providers.dart';
import 'package:platform_admin_app/src/features/billing/billing_models.dart';
import 'package:platform_admin_app/src/features/billing/billing_providers.dart';
import 'package:platform_admin_app/src/platform_catalogue_models.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_dashboard_models.dart';
import 'package:platform_admin_app/src/platform_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_shell.dart';
import 'package:reference_data/reference_data.dart';

import 'shot.dart';

class TestPlatformAuthController extends AuthController {
  TestPlatformAuthController([this._session = fixturePlatformSession]);

  final Session? _session;

  /// M0-08: forgot-password calls under test; set [forgotFailureCode]
  /// (e.g. 'RATE_LIMITED') to make the next call throw AppFailure.
  final List<String> forgotCalls = <String>[];
  String? forgotFailureCode;

  @override
  Future<void> forgotPassword(String email) async {
    forgotCalls.add(email);
    if (forgotFailureCode != null) {
      throw AppFailure(code: forgotFailureCode!, messageKey: 'error.generic');
    }
  }

  final List<({String currentPassword, String newPassword})>
  changePasswordCalls = <({String currentPassword, String newPassword})>[];

  Object? changePasswordError;
  int signOutCalls = 0;

  @override
  Future<Session?> build() async => _session;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    changePasswordCalls.add((
      currentPassword: currentPassword,
      newPassword: newPassword,
    ));
    final error = changePasswordError;
    if (error != null) throw error;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    state = const AsyncValue<Session?>.data(null);
  }
}

const Session fixturePlatformSession = Session(
  // Unsigned JWT-shaped token with role PLATFORM_OWNER: the client only
  // reads claims for labels/gating (M2-04), the server verifies signatures.
  accessToken: 'eyJhbGciOiJub25lIn0.eyJyb2xlIjoiUExBVEZPUk1fT1dORVIifQ.sig',
  refreshToken: 'test-refresh',
  user: User(
    id: 'platform-admin-1',
    email: 'platform.admin@truereport.test',
    displayName: 'Amina Al Mansoor',
    platformAdmin: true,
    totpEnabled: false,
  ),
  memberships: <Membership>[],
);

/// Same platform operator with a different sub-role claim (M2-04 gating).
Session platformSessionWithSubRole(String roleClaim) => Session(
  accessToken:
      'eyJhbGciOiJub25lIn0.'
      '${base64Url.encode(utf8.encode(jsonEncode({'role': roleClaim}))).replaceAll('=', '')}'
      '.sig',
  refreshToken: 'test-refresh',
  user: fixturePlatformSession.user,
  memberships: const <Membership>[],
);

/// Deterministic served zone catalog for widget/shots tests (M0-05).
const List<String> fixtureTimezones = <String>[
  'Asia/Dubai',
  'Asia/Riyadh',
  'Europe/Berlin',
  'UTC',
];

const List<ReferenceRecord> fixtureWorkshopStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'ACTIVE',
    labelKey: 'statusActive',
    tone: 'success',
    order: 1,
  ),
  ReferenceRecord(
    code: 'DISABLED',
    labelKey: 'statusDisabled',
    tone: 'danger',
    order: 2,
  ),
];

const List<ReferenceRecord> fixtureChecklistStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'DRAFT',
    labelKey: 'statusDraft',
    tone: 'neutral',
    order: 1,
  ),
  ReferenceRecord(
    code: 'PUBLISHED',
    labelKey: 'statusPublished',
    tone: 'success',
    order: 2,
  ),
  ReferenceRecord(
    code: 'RETIRED',
    labelKey: 'statusRetired',
    tone: 'danger',
    order: 3,
  ),
];

const List<ReferenceRecord> fixtureHealthStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'OK',
    labelKey: 'statusHealthy',
    tone: 'success',
    order: 1,
  ),
  ReferenceRecord(
    code: 'WARNING',
    labelKey: 'statusWarning',
    tone: 'warning',
    order: 2,
  ),
  ReferenceRecord(
    code: 'ERROR',
    labelKey: 'statusError',
    tone: 'danger',
    order: 3,
  ),
];

const List<ReferenceRecord> fixtureJobStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'DRAFT',
    labelKey: 'statusDraft',
    tone: 'neutral',
    order: 1,
  ),
  ReferenceRecord(
    code: 'ASSIGNED',
    labelKey: 'statusAssigned',
    tone: 'neutral',
    order: 2,
  ),
  ReferenceRecord(
    code: 'IN_PROGRESS',
    labelKey: 'statusInProgress',
    tone: 'neutral',
    order: 3,
  ),
  ReferenceRecord(
    code: 'PENDING_REVIEW',
    labelKey: 'statusPendingReview',
    tone: 'warning',
    order: 4,
  ),
  ReferenceRecord(
    code: 'APPROVED',
    labelKey: 'statusApproved',
    tone: 'success',
    order: 5,
  ),
  ReferenceRecord(
    code: 'PUBLISHED',
    labelKey: 'statusPublished',
    tone: 'success',
    order: 6,
  ),
  ReferenceRecord(
    code: 'REJECTED',
    labelKey: 'statusRejected',
    tone: 'danger',
    order: 7,
  ),
];

const List<ReferenceRecord> fixtureDocumentTypeStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'ACTIVE',
    labelKey: 'statusActive',
    tone: 'success',
    order: 1,
  ),
  ReferenceRecord(
    code: 'RETIRED',
    labelKey: 'statusRetired',
    tone: 'neutral',
    order: 2,
  ),
];

const List<ReferenceRecord> fixtureResultEnums = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PASS',
    labelKey: 'resultPass',
    tone: 'success',
    order: 1,
  ),
  ReferenceRecord(
    code: 'ATTENTION',
    labelKey: 'resultAttention',
    tone: 'warning',
    order: 2,
  ),
  ReferenceRecord(
    code: 'DEFECT',
    labelKey: 'resultDefect',
    tone: 'danger',
    order: 3,
  ),
];

const List<ReferenceRecord> fixtureEvidenceTypeEnums = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PHOTO',
    labelKey: 'evidencePhoto',
    tone: 'info',
    order: 1,
  ),
  ReferenceRecord(
    code: 'VIDEO',
    labelKey: 'evidenceVideo',
    tone: 'info',
    order: 2,
  ),
];

const List<ReferenceRecord> fixtureInputTypeEnums = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PASS_FAIL',
    labelKey: 'inputPassFail',
    tone: 'neutral',
    order: 1,
  ),
  ReferenceRecord(
    code: 'MEASUREMENT',
    labelKey: 'inputMeasurement',
    tone: 'neutral',
    order: 2,
  ),
];

const List<ReferenceRecord> fixtureMeasurementDirectionEnums =
    <ReferenceRecord>[
      ReferenceRecord(
        code: 'HIGHER_IS_BETTER',
        labelKey: 'directionHigherIsBetter',
        tone: 'neutral',
        order: 1,
      ),
      ReferenceRecord(
        code: 'LOWER_IS_BETTER',
        labelKey: 'directionLowerIsBetter',
        tone: 'neutral',
        order: 2,
      ),
    ];

const List<ReferenceRecord> fixtureContentTypeEnums = <ReferenceRecord>[
  ReferenceRecord(
    code: 'CATEGORY',
    labelKey: 'contentCategory',
    tone: 'neutral',
    order: 1,
  ),
  ReferenceRecord(
    code: 'ITEM',
    labelKey: 'contentItem',
    tone: 'neutral',
    order: 2,
  ),
];

/// Production English bundle (common merged under platform-admin, the same
/// order the client's mergedMessages() uses), cached per process. Test
/// harnesses seed it via setRemoteEnglish(...) so a key a widget uses but a
/// hand-written test map forgot renders real English instead of ''.
Map<String, String>? _cachedPlatformEnglishBundle;

Map<String, String> loadPlatformEnglishBundle() {
  final cached = _cachedPlatformEnglishBundle;
  if (cached != null) return cached;
  Map<String, String> readBundle(String path) {
    final decoded =
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    return decoded.map((key, value) => MapEntry(key, value.toString()));
  }

  final merged = <String, String>{
    ...readBundle('../../../server/src/main/resources/i18n/common/en.json'),
    ...readBundle(
      '../../../server/src/main/resources/i18n/platform_admin/en.json',
    ),
  };
  _cachedPlatformEnglishBundle = Map<String, String>.unmodifiable(merged);
  return merged;
}

/// English copy seeded for shell chrome and navigation labels in tests/shots.
const Map<String, String> platformShellMessages = <String, String>{
  'nav.dashboard': 'Dashboard',
  'nav.workshops': 'Workshops',
  'nav.checklist': 'Checklist',
  'nav.reports': 'Reports',
  'page.profile.title': 'Profile',
  'page.languages.title': 'Language registry',
  'page.audit.title': 'Audit log',
  'header.title': 'Platform Admin',
  'header.account': 'Account',
  'header.language': 'Language',
  'header.languageSelector': 'Select language',
  'header.notifications': 'Notifications',
  'header.help': 'Help',
  'header.help.title': 'Help & support',
  'header.help.body': 'Contact platform support or read the admin guide.',
  'header.help.contact': 'support@truereport.test',
  'header.help.docs': 'Open admin guide',
  'header.notifications.title': 'Notifications',
  'header.notifications.empty': 'No notifications yet',
  'header.notifications.emptyBody':
      "You're all caught up. New platform alerts will appear here.",
  'role.platformAdmin': 'Platform Admin',
  'button.signOut': 'Sign out',
  'button.cancel': 'Cancel',
};

/// Seeds the production English bundle, then builds UiStrings with the
/// caller's map as pure overrides (overrides win over the bundle).
UiStrings _seededUiStrings(Map<String, String>? overrides) {
  setRemoteEnglish(loadPlatformEnglishBundle());
  return UiStrings.fromRemoteEnglish(overrides ?? platformShellMessages);
}

List<Override> platformBaseOverrides({
  Session? session = fixturePlatformSession,
  TestPlatformAuthController? authController,
  Map<String, String>? messages,
  List<Override> extra = const <Override>[],
  bool bundledStrings = false,
  String bundledLocale = 'en',
}) {
  return <Override>[
    authControllerProvider.overrideWith(
      () => authController ?? TestPlatformAuthController(session),
    ),
    // Bundle mode (L2-01): skip the map-backed UiStrings override so the
    // real bridge provider runs, seeded at [bundledLocale].
    if (!bundledStrings)
      uiStringsProvider.overrideWithValue(_seededUiStrings(messages)),
    if (bundledStrings)
      bundledLocaleProvider(UiMessageClients.platformAdmin).overrideWith(
        () => BundledLocaleController(
          UiMessageClients.platformAdmin,
          initialCode: bundledLocale,
        ),
      ),
    // Mirrors platformAppScope: bundled switches sync via the (possibly
    // fake) platform config API.
    bundledLanguageSyncProvider.overrideWith((ref) {
      final api = ref.read(platformConfigApiProvider);
      return (String code) async => api.setMeLanguage(code);
    }),
    statusesProvider.overrideWith((ref, domain) async {
      switch (domain) {
        case 'workshop':
          return fixtureWorkshopStatuses;
        case 'job':
          return fixtureJobStatuses;
        case 'checklist':
          return fixtureChecklistStatuses;
        case 'health':
          return fixtureHealthStatuses;
        case 'document-type':
        case 'documentType':
          return fixtureDocumentTypeStatuses;
        default:
          return const <ReferenceRecord>[];
      }
    }),
    enumsProvider.overrideWith((ref, code) async {
      switch (code) {
        case 'result':
          return fixtureResultEnums;
        case 'evidence-type':
          return fixtureEvidenceTypeEnums;
        case 'input-type':
        case 'input_type':
          return fixtureInputTypeEnums;
        case 'measurement-direction':
        case 'measurement_direction':
          return fixtureMeasurementDirectionEnums;
        case 'content-type':
        case 'content_type':
          return fixtureContentTypeEnums;
        default:
          return const <ReferenceRecord>[];
      }
    }),
    ...extra,
  ];
}

/// Mounts [child] in the platform shell at [route].
///
/// Console pages used to render this chrome themselves; M1-07 hoisted the
/// shell to the router, so mini-router tests in this app wrap the page to
/// keep the exact tree they had before.
Widget inShell(String route, Widget child) =>
    PtShell(currentRoute: route, child: child);

/// Mounts [child] inside [PtShell] at [route] using [pumpShot].
Future<void> mountInShell(
  WidgetTester tester, {
  required String route,
  required Widget child,
  Size size = const Size(1440, 900),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  List<Override> overrides = const <Override>[],
  bool showStrip = true,
}) {
  return pumpShot(
    tester,
    size: size,
    locale: locale,
    textScale: textScale,
    overrides: platformBaseOverrides(extra: overrides),
    child: PtShell(currentRoute: route, showStrip: showStrip, child: child),
  );
}

final HierarchyWorkshop fixtureWorkshop = HierarchyWorkshop.fromJson(
  const <String, dynamic>{
    'id': 'ws-1',
    'name': 'Al Rashid Motors',
    'branchName': 'Dubai Al Quoz',
    'status': 'ACTIVE',
    'memberCount': 4,
    'contactEmail': 'ops@alrashid.ae',
    'autoSyncMasterCatalog': true,
    'admins': <Map<String, dynamic>>[
      <String, dynamic>{
        'userId': 'u-admin-1',
        'displayName': 'Nora Al Mansoor',
        'email': 'nora@alrashid.ae',
        'emailMasked': 'n***@alrashid.ae',
        'role': 'WORKSHOP_ADMIN',
        'status': 'ACTIVE',
        'workshopId': 'ws-1',
        'primary': true,
      },
    ],
    'technicians': <Map<String, dynamic>>[
      <String, dynamic>{
        'userId': 'u-tech-1',
        'displayName': 'Tariq Hassan',
        'email': 'tariq@alrashid.ae',
        'emailMasked': 't***@alrashid.ae',
        'role': 'TECHNICIAN',
        'status': 'ACTIVE',
        'workshopId': 'ws-1',
        'primary': false,
      },
    ],
    'pendingInvitations': <Map<String, dynamic>>[],
  },
);

final HierarchyResponse fixtureHierarchy = HierarchyResponse(
  workshops: <HierarchyWorkshop>[
    fixtureWorkshop,
    HierarchyWorkshop.fromJson(const <String, dynamic>{
      'id': 'ws-2',
      'name': 'Gulf Star Auto',
      'branchName': 'Abu Dhabi Mussafah',
      'status': 'DISABLED',
      'memberCount': 2,
      'contactEmail': 'info@gulfstar.ae',
      'autoSyncMasterCatalog': false,
      'admins': <Map<String, dynamic>>[],
      'technicians': <Map<String, dynamic>>[],
      'pendingInvitations': <Map<String, dynamic>>[],
    }),
  ],
  totalWorkshops: 2,
  totalAccounts: 6,
);

// ---------------------------------------------------------------------------
// M3-07 billing console fixtures (fixed dates so goldens never drift)
// ---------------------------------------------------------------------------

const Map<String, dynamic> _starterPlanJson = <String, dynamic>{
  'id': 'plan-starter',
  'code': 'STARTER',
  'name': 'Starter',
  'priceMinor': 14900,
  'currency': 'AED',
  'vatRateBps': 500,
  'includedSeats': 5,
  'includedBranches': 1,
  'includedJobsMonthly': 200,
  'storageSoftBytes': 10737418240,
  'deliveriesSoftMonthly': 500,
};

final PlatformBillingPlan fixtureBillingPlan = PlatformBillingPlan.fromJson(
  _starterPlanJson,
);

final List<PlatformBillingPlan> fixtureBillingPlans = <PlatformBillingPlan>[
  fixtureBillingPlan,
  PlatformBillingPlan.fromJson(<String, dynamic>{
    ..._starterPlanJson,
    'id': 'plan-growth',
    'code': 'GROWTH',
    'name': 'Growth',
    'priceMinor': 44900,
    'includedSeats': 25,
    'includedBranches': 5,
    'includedJobsMonthly': 1000,
    'storageSoftBytes': 53687091200,
    'deliveriesSoftMonthly': 2500,
  }),
  PlatformBillingPlan.fromJson(<String, dynamic>{
    ..._starterPlanJson,
    'id': 'plan-enterprise',
    'code': 'ENTERPRISE',
    'name': 'Enterprise',
    'priceMinor': 149900,
    'includedSeats': 100,
    'includedBranches': 999,
    'includedJobsMonthly': 5000,
    'storageSoftBytes': 268435456000,
    'deliveriesSoftMonthly': 10000,
  }),
];

final PlatformBillingSummary fixtureBillingSummary =
    PlatformBillingSummary.fromJson(<String, dynamic>{
      'organisationId': 'org-1',
      'organisationName': 'Al Rashid Motors',
      'status': 'TRIALING',
      'currentPeriodStart': '2026-12-01T00:00:00',
      'currentPeriodEnd': '2026-12-31T00:00:00',
      'trialEndsAt': '2026-12-31T00:00:00',
      'blocked': false,
      'plan': _starterPlanJson,
      'usage': <String, dynamic>{
        'seatsUsed': 3,
        'jobsUsed': 12,
        'deliveriesSent': 4,
        'storageBytes': 5242880,
        'jobsOverage': 0,
        'estimatedOverageMinor': 0,
      },
    });

final PlatformBillingPage fixtureBillingPage = PlatformBillingPage.fromJson(
  <String, dynamic>{
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'organisationId': 'org-1',
        'organisationName': 'Al Rashid Motors',
        'status': 'TRIALING',
        'currentPeriodStart': '2026-12-01T00:00:00',
        'currentPeriodEnd': '2026-12-31T00:00:00',
        'blocked': false,
        'plan': _starterPlanJson,
        'usage': <String, dynamic>{
          'seatsUsed': 3,
          'jobsUsed': 12,
          'deliveriesSent': 4,
          'storageBytes': 5242880,
        },
      },
      <String, dynamic>{
        'organisationId': 'org-2',
        'organisationName': 'Gulf Star Auto',
        'status': 'SUSPENDED',
        'currentPeriodStart': '2026-11-01T00:00:00',
        'currentPeriodEnd': '2026-11-30T00:00:00',
        'graceEndsAt': '2026-12-14T00:00:00',
        'blocked': true,
        'plan': <String, dynamic>{
          ..._starterPlanJson,
          'id': 'plan-growth',
          'code': 'GROWTH',
          'name': 'Growth',
          'priceMinor': 44900,
        },
        'usage': <String, dynamic>{
          'seatsUsed': 7,
          'jobsUsed': 240,
          'deliveriesSent': 30,
          'storageBytes': 104857600,
        },
      },
    ],
    'total': 2,
    'page': 0,
    'size': 20,
  },
);

const Map<String, dynamic> _draftInvoiceJson = <String, dynamic>{
  'id': 'inv-1',
  'organisationId': 'org-1',
  'subscriptionId': 'sub-1',
  'buyerName': 'Al Rashid Motors',
  'status': 'DRAFT',
  'subtotalMinor': 14900,
  'vatRateBps': 500,
  'vatMinor': 745,
  'totalMinor': 15645,
  'currency': 'AED',
  'periodStart': '2026-11-01',
  'periodEnd': '2026-11-30',
  'createdAt': '2026-12-01T08:00:00',
};

final Map<String, dynamic> _issuedInvoiceJson = <String, dynamic>{
  ..._draftInvoiceJson,
  'id': 'inv-2',
  'number': 'INV-2026-000042',
  'status': 'ISSUED',
  'issuedAt': '2026-12-01T09:00:00',
  'dueAt': '2026-12-31T09:00:00',
};

final PlatformInvoice fixtureDraftInvoice = PlatformInvoice.fromJson(
  _draftInvoiceJson,
);

final PlatformInvoice fixtureIssuedInvoice = PlatformInvoice.fromJson(
  _issuedInvoiceJson,
);

final PlatformInvoicePage fixtureInvoicePage = PlatformInvoicePage.fromJson(
  <String, dynamic>{
    'items': <Map<String, dynamic>>[_draftInvoiceJson, _issuedInvoiceJson],
    'total': 2,
    'page': 0,
    'size': 50,
  },
);

final PlatformInvoiceDetail fixtureInvoiceDetail =
    PlatformInvoiceDetail.fromJson(<String, dynamic>{
      'invoice': _issuedInvoiceJson,
      'sellerName': 'TrueReport',
      'paidMinor': 0,
      'balanceMinor': 15645,
      'lines': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'line-1',
          'description': 'Starter plan - November 2026',
          'quantity': 1,
          'unitAmountMinor': 14900,
          'lineTotalMinor': 14900,
          'kind': 'PLAN',
        },
      ],
      'payments': <Map<String, dynamic>>[],
    });

// Relative to now so goldens never drift.
final PlatformDashboard fixtureDashboard = PlatformDashboard.fromJson(
  <String, dynamic>{
    'days': 14,
    'generatedAt': DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 8))
        .toIso8601String(),
    'today': <String, dynamic>{
      'date': '2026-12-03',
      'created': 8,
      'published': 6,
    },
    'previousCreated': 22,
    'previousPublished': 18,
    'trend': <Map<String, dynamic>>[
      <String, dynamic>{'date': '2026-12-01', 'created': 4, 'published': 3},
      <String, dynamic>{'date': '2026-12-02', 'created': 6, 'published': 5},
      <String, dynamic>{'date': '2026-12-03', 'created': 8, 'published': 6},
    ],
    'turnaround': <String, dynamic>{'averageMinutes': 135, 'sampleSize': 14},
    'quality': <String, dynamic>{
      'averageScore': 86,
      'scoredJobs': 14,
      'safetyCappedJobs': 2,
      'grades': <Map<String, dynamic>>[
        <String, dynamic>{'grade': 'A', 'count': 7},
        <String, dynamic>{'grade': 'B', 'count': 5},
        <String, dynamic>{'grade': 'C', 'count': 2},
      ],
    },
    'workshops': <String, dynamic>{
      'total': 12,
      'active': 10,
      'disabled': 2,
      'createdInRange': 2,
      'top': <Map<String, dynamic>>[
        <String, dynamic>{
          'workshopId': 'ws-1',
          'name': 'Al Rashid Motors',
          'jobs': 18,
          'published': 14,
        },
      ],
    },
    'staff': <String, dynamic>{
      'admins': 14,
      'technicians': 42,
      'createdInRange': 4,
    },
    'jobs': <String, dynamic>{
      'total': 120,
      'active': 18,
      'pendingReview': 5,
      'published': 97,
      'publishedInRange': 24,
      'byStatus': <String, dynamic>{
        'PUBLISHED': 97,
        'PENDING_REVIEW': 5,
        'IN_PROGRESS': 18,
      },
    },
    'config': <String, dynamic>{
      'templates': 4,
      'templateVersions': 7,
      'categories': 10,
      'items': 68,
      'languagesLive': 2,
      'languagesTranslating': 1,
      'languagesReview': 1,
      'languagesDraft': 0,
    },
    'reports': <String, dynamic>{
      'versions': 97,
      'published': 97,
      'documents': 97,
      'readyDocuments': 95,
      'failedDocuments': 2,
      'exportBytes': 524288,
      'activeLinks': 61,
      'revokedLinks': 3,
    },
    'topTemplates': <Map<String, dynamic>>[
      <String, dynamic>{
        'templateId': 'tpl-1',
        'name': '50-Point Pre-Purchase',
        'jobs': 18,
        'published': 14,
      },
    ],
    'activity': <Map<String, dynamic>>[],
  },
);

final List<PlatformCategory> fixtureCategories = <PlatformCategory>[
  PlatformCategory.fromJson(const <String, dynamic>{
    'id': 'cat-1',
    'code': 'ENGINE_BAY',
    'name': 'Engine & Drivetrain',
    'description': 'Core powertrain and fluid checks',
    'sortOrder': 1,
    'active': true,
    'itemCount': 2,
  }),
  PlatformCategory.fromJson(const <String, dynamic>{
    'id': 'cat-2',
    'code': 'BRAKES_SUSPENSION',
    'name': 'Brakes & Suspension',
    'description': 'Pads, rotors, dampers and alignment',
    'sortOrder': 2,
    'active': true,
    'itemCount': 1,
  }),
];

final List<PlatformItem> fixtureItems = <PlatformItem>[
  PlatformItem.fromJson(const <String, dynamic>{
    'id': 'item-1',
    'stableCode': 'ENG-OIL-LEAK',
    'categoryId': 'cat-1',
    'categoryName': 'Engine & Drivetrain',
    'label': 'Engine oil leak check',
    'status': 'PUBLISHED',
    'versionNo': 2,
    'safetyCritical': true,
    'inputType': 'PASS_FAIL',
    'evidenceRequirement': 'REQUIRED',
  }),
  PlatformItem.fromJson(const <String, dynamic>{
    'id': 'item-2',
    'stableCode': 'BRK-PAD-DEPTH',
    'categoryId': 'cat-2',
    'categoryName': 'Brakes & Suspension',
    'label': 'Front brake pad thickness',
    'status': 'DRAFT',
    'versionNo': 1,
    'safetyCritical': false,
    'inputType': 'MEASUREMENT',
    'evidenceRequirement': 'OPTIONAL',
  }),
];

final PlatformItemDetail fixtureItemDetail = PlatformItemDetail.fromJson(
  const <String, dynamic>{
    'id': 'item-1',
    'stableCode': 'ENG-OIL-LEAK',
    'categoryId': 'cat-1',
    'categoryName': 'Engine & Drivetrain',
    'label': 'Engine oil leak check',
    'status': 'PUBLISHED',
    'currentVersionNo': 2,
    'versions': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'iv-2',
        'versionNo': 2,
        'status': 'PUBLISHED',
        'label': 'Engine oil leak check',
        'instruction': 'Inspect valve cover, oil pan and main seals.',
        'safetyCritical': true,
        'translations': <Map<String, dynamic>>[
          <String, dynamic>{
            'lang': 'en',
            'label': 'Engine oil leak check',
            'instruction': 'Inspect valve cover, oil pan and main seals.',
          },
        ],
      },
    ],
  },
);

final ItemConfig fixtureItemConfig = ItemConfig.fromJson(
  const <String, dynamic>{
    'itemId': 'item-1',
    'versionId': 'iv-2',
    'inputType': 'PASS_FAIL',
    'evidenceRequirement': 'REQUIRED',
    'minPhotos': 1,
  },
);

final List<OptionSet> fixtureOptionSets = <OptionSet>[
  OptionSet.fromJson(const <String, dynamic>{
    'id': 'os-1',
    'code': 'STANDARD_PASS_FAIL',
    'name': 'Standard Pass / Attention / Defect',
    'status': 'ACTIVE',
    'values': <Map<String, dynamic>>[
      <String, dynamic>{'id': 'ov-1', 'code': 'PASS', 'label': 'Pass'},
      <String, dynamic>{
        'id': 'ov-2',
        'code': 'ATTENTION',
        'label': 'Attention',
      },
      <String, dynamic>{'id': 'ov-3', 'code': 'DEFECT', 'label': 'Defect'},
    ],
  }),
];

final List<PlatformTemplateSummary> fixtureTemplates =
    <PlatformTemplateSummary>[
      PlatformTemplateSummary.fromJson(const <String, dynamic>{
        'id': 'tpl-1',
        'code': 'PRE-PURCHASE-50',
        'name': '50-Point Pre-Purchase',
        'description': 'Full diagnostic and safety inspection',
        'status': 'ACTIVE',
        'currentPublishedVersionId': 'tv-1',
        'versionCount': 1,
        'currentVersionNo': 1,
        'versions': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'tv-1',
            'versionNo': 1,
            'status': 'PUBLISHED',
            'publishedAt': '2026-11-15T10:00:00Z',
          },
        ],
        'categories': <Map<String, dynamic>>[],
      }),
    ];

final PlatformTemplateVersion fixtureTemplateVersion =
    PlatformTemplateVersion.fromJson(const <String, dynamic>{
      'id': 'tv-1',
      'templateId': 'tpl-1',
      'versionNo': 1,
      'status': 'PUBLISHED',
      'categoryCount': 1,
      'itemCount': 1,
      'categories': <Map<String, dynamic>>[
        <String, dynamic>{
          'categoryId': 'cat-1',
          'code': 'ENGINE_BAY',
          'name': 'Engine & Drivetrain',
          'sortOrder': 1,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'itemId': 'item-1',
              'versionId': 'iv-2',
              'stableCode': 'ENG-OIL-LEAK',
              'label': 'Engine oil leak check',
              'sortOrder': 1,
            },
          ],
        },
      ],
    });

final ConfigHealth fixtureConfigHealth = ConfigHealth.fromJson(
  const <String, dynamic>{
    'healthy': true,
    'checks': <Map<String, dynamic>>[
      <String, dynamic>{
        'code': 'PUBLISHED_ITEMS',
        'status': 'OK',
        'message': 'All active templates reference published item versions.',
      },
    ],
  },
);

final List<PlatformLanguage> fixturePlatformLanguages = <PlatformLanguage>[
  PlatformLanguage.fromJson(const <String, dynamic>{
    'code': 'en',
    'name': 'English',
    'nativeName': 'English',
    'direction': 'LTR',
    'status': 'LIVE',
    'active': true,
    'isDefault': true,
  }),
  PlatformLanguage.fromJson(const <String, dynamic>{
    'code': 'ar',
    'name': 'Arabic',
    'nativeName': 'العربية',
    'direction': 'RTL',
    'status': 'LIVE',
    'active': true,
    'isDefault': false,
  }),
];

final List<ReportDocumentType> fixtureDocumentTypes = <ReportDocumentType>[
  ReportDocumentType.fromJson(const <String, dynamic>{
    'id': 'doc-1',
    'code': 'CUSTOMER_PDF',
    'name': 'Customer Inspection PDF',
    'status': 'ACTIVE',
    'sortOrder': 1,
  }),
];

// Relative to now so goldens never drift.
final AuditEventPage fixtureAuditEventPage = AuditEventPage(
  items: <PlatformAuditEvent>[
    PlatformAuditEvent.fromJson(<String, dynamic>{
      'id': 'aud-1',
      'action': 'WORKSHOP_CREATED',
      'entityType': 'WORKSHOP',
      'entityId': 'ws-1',
      'actorRole': 'PLATFORM_ADMIN',
      'occurredAt': DateTime.now()
          .toUtc()
          .subtract(const Duration(days: 8))
          .toIso8601String(),
      'reasonCode': 'ONBOARDING',
      'metadataJson': '{"name":"Al Rashid Motors"}',
    }),
  ],
  total: 1,
  page: 0,
  size: 25,
);

final List<TranslationReviewItem> fixtureTranslationReviewItems =
    <TranslationReviewItem>[
      TranslationReviewItem.fromJson(const <String, dynamic>{
        'entityType': 'ITEM',
        'entityId': 'item-1',
        'field': 'label',
        'lang': 'ar',
        'body': 'فحص تسرب زيت المحرك',
        'origin': 'MACHINE',
        'status': 'PENDING_REVIEW',
        'provider': 'GEMINI',
        'sourceText': 'Engine oil leak check',
        'safetyCritical': true,
        'reviewNote': '',
      }),
      TranslationReviewItem.fromJson(const <String, dynamic>{
        'entityType': 'ITEM',
        'entityId': 'item-2',
        'field': 'instruction',
        'lang': 'ar',
        'body': 'افحص وسادات الفرامل الأمامية وأقراصها والخراطيم المرنة بحثاً عن أي تآكل أو تشقق أو تسرب للسائل',
        'origin': 'MACHINE',
        'status': 'PENDING_REVIEW',
        'provider': 'GEMINI',
        'sourceText':
            'Inspect the front brake pads, discs and flexible hoses for '
            'wear, cracking or fluid leaks before the next scheduled '
            'service interval',
        'safetyCritical': false,
        'reviewNote': '',
      }),
      TranslationReviewItem.fromJson(const <String, dynamic>{
        'entityType': 'CATEGORY',
        'entityId': 'cat-1',
        'field': 'nameEn',
        'lang': 'ar',
        'body': 'المحرك وناقل الحركة',
        'origin': 'MACHINE',
        'status': 'PENDING_REVIEW',
        'provider': 'GEMINI',
        'sourceText': 'Engine & Drivetrain',
        'safetyCritical': false,
        'reviewNote': '',
      }),
      TranslationReviewItem.fromJson(const <String, dynamic>{
        'entityType': 'ITEM',
        'entityId': 'item-3',
        'field': 'label',
        'lang': 'ar',
        'body': 'فحص مستوى زيت المحرك',
        'origin': 'MANUAL',
        'status': 'PENDING_REVIEW',
        'provider': '',
        'sourceText': 'Engine oil level check',
        'safetyCritical': true,
        'reviewNote': '',
      }),
      TranslationReviewItem.fromJson(const <String, dynamic>{
        'entityType': 'ITEM',
        'entityId': 'item-4',
        'field': 'label',
        'lang': 'ar',
        'body': 'فحص ضغط الإطارات',
        'origin': 'MANUAL',
        'status': 'REVIEWED',
        'provider': '',
        'sourceText': 'Tyre pressure placard check',
        'safetyCritical': false,
        'reviewNote': 'Checked against source terminology',
      }),
      TranslationReviewItem.fromJson(const <String, dynamic>{
        'entityType': 'ITEM',
        'entityId': 'item-5',
        'field': 'label',
        'lang': 'ar',
        'body': 'فحص سائل الفرامل',
        'origin': 'MACHINE',
        'status': 'STALE',
        'provider': 'GEMINI',
        'sourceText': 'Brake fluid condition check',
        'safetyCritical': false,
        'reviewNote': 'Source changed after translation',
      }),
    ];

// Targets (420) exceed the state total (417) so `missing` is 3 and the
// subtitle clamp (`covered` never above `targets`) is exercised against a
// summary whose rows can also outnumber targets in the clamp test.
final TranslationReviewSummary fixtureTranslationReviewSummary =
    TranslationReviewSummary.fromJson(const <String, dynamic>{
      'lang': 'ar',
      'states': <String, dynamic>{
        'PENDING_REVIEW': 4,
        'REVIEWED': 410,
        'STALE': 3,
      },
      'safetyCriticalPendingReview': 2,
      'safetyCriticalBlocked': 0,
      'targets': 420,
      'jobs': <String, dynamic>{
        'pending': 0,
        'running': 0,
        'done': 0,
        'failed': 0,
      },
    });

/// Summary variant with machine-translation jobs in flight and failures, for
/// the jobs-strip and failed-jobs banner goldens/tests.
final TranslationReviewSummary fixtureTranslationReviewSummaryWithJobs =
    TranslationReviewSummary.fromJson(const <String, dynamic>{
      'lang': 'ar',
      'states': <String, dynamic>{
        'PENDING_REVIEW': 4,
        'REVIEWED': 410,
        'STALE': 3,
      },
      'safetyCriticalPendingReview': 2,
      'safetyCriticalBlocked': 0,
      'targets': 420,
      'jobs': <String, dynamic>{
        'pending': 5,
        'running': 2,
        'done': 40,
        'failed': 3,
      },
    });

final List<FailedTranslationJob> fixtureFailedTranslationJobs =
    <FailedTranslationJob>[
      FailedTranslationJob.fromJson(const <String, dynamic>{
        'entityType': 'ITEM',
        'entityId': 'item-9',
        'field': 'label',
        'source': 'Mirror adjustment check',
        'error': 'TRUNCATED',
      }),
      FailedTranslationJob.fromJson(const <String, dynamic>{
        'entityType': 'ITEM',
        'entityId': 'item-10',
        'field': 'instruction',
        'source': 'Rotate the steering wheel lock to lock',
        'error': 'NO_CHANGE',
      }),
      FailedTranslationJob.fromJson(const <String, dynamic>{
        'entityType': 'CATEGORY',
        'entityId': 'cat-9',
        'field': 'nameEn',
        'source': 'Electrical & Battery',
        'error': 'RATE_LIMITED',
      }),
    ];

/// Provider overrides for all screens in route matrix and baseline shots.
List<Override> platformScreenOverrides({
  Session? session = fixturePlatformSession,
  List<Override> extra = const [],
}) {
  return platformBaseOverrides(
    session: session,
    extra: <Override>[
      timezonesProvider.overrideWith((ref) async => fixtureTimezones),
      hierarchyStateProvider.overrideWith((ref) async => fixtureHierarchy),
      platformDashboardProvider.overrideWith(
        (ref, days) async => fixtureDashboard,
      ),
      overviewProvider.overrideWith(
        (ref) async => OverviewSummary.fromJson(const <String, dynamic>{}),
      ),
      categoriesProvider.overrideWith((ref) async => fixtureCategories),
      itemsProvider.overrideWith((ref, query) async => fixtureItems),
      itemDetailProvider.overrideWith((ref, id) async => fixtureItemDetail),
      itemConfigProvider.overrideWith((ref, key) async => fixtureItemConfig),
      optionSetsProvider.overrideWith((ref) async => fixtureOptionSets),
      optionSetValuesProvider.overrideWith(
        (ref, id) async => fixtureOptionSets.first.values,
      ),
      masterTemplatesProvider.overrideWith((ref) async => fixtureTemplates),
      masterTemplateDetailProvider.overrideWith(
        (ref, id) async => fixtureTemplates.first,
      ),
      masterTemplateVersionProvider.overrideWith(
        (ref, key) async => fixtureTemplateVersion,
      ),
      impactProvider.overrideWith(
        (ref, key) async => ImpactAnalysis.fromJson(const <String, dynamic>{}),
      ),
      configHealthProvider.overrideWith((ref) async => fixtureConfigHealth),
      configReleasesProvider.overrideWith(
        (ref) async => const <ConfigRelease>[],
      ),
      documentTypesProvider.overrideWith((ref) async => fixtureDocumentTypes),
      auditEventsProvider.overrideWith(
        (ref) async => fixtureAuditEventPage.items,
      ),
      auditEventsPageProvider.overrideWith(
        (ref, query) async => fixtureAuditEventPage,
      ),
      translationReviewLanguagesProvider.overrideWith(
        (ref) async => fixturePlatformLanguages,
      ),
      translationReviewQueueProvider.overrideWith(
        (ref, key) async => fixtureTranslationReviewItems,
      ),
      failedTranslationJobsProvider.overrideWith(
        (ref, key) async => const <FailedTranslationJob>[],
      ),
      translationReviewSummaryProvider.overrideWith(
        (ref, key) async => fixtureTranslationReviewSummary,
      ),
      // M3-07 billing console (the API stub in billing tests overrides the
      // write methods; these keep every screen render deterministic).
      billingPlansProvider.overrideWith((ref) async => fixtureBillingPlans),
      billingSubscriptionsProvider.overrideWith(
        (ref, query) async => fixtureBillingPage,
      ),
      billingSubscriptionProvider.overrideWith(
        (ref, organisationId) async => fixtureBillingSummary,
      ),
      billingInvoicesProvider.overrideWith(
        (ref, organisationId) async => fixtureInvoicePage,
      ),
      billingInvoiceDetailProvider.overrideWith(
        (ref, id) async => fixtureInvoiceDetail,
      ),
      ...extra,
    ],
  );
}
