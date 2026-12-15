import 'package:core/core.dart';
import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

class TestAuthController extends AuthController {
  TestAuthController(this._session);

  final Session _session;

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

  @override
  Future<Session?> build() async => _session;

  @override
  Future<void> signOut() async {
    state = const AsyncValue<Session?>.data(null);
  }
}

/// Signed-out auth for sign-in screens (L2-02 bundled boot tests).
class TestSignedOutController extends AuthController {
  @override
  Future<Session?> build() async => null;
}

class TestLanguageController extends UiMessageController {
  TestLanguageController(this._selection)
    : super(UiMessageClients.workshopAdmin);

  final UiMessageState _selection;

  @override
  UiMessageState build() => _selection;

  @override
  Future<bool> useLanguage(String languageCode) async {
    state = state.copyWith(activeLanguage: languageCode);
    return true;
  }
}

const Session fixtureSession = Session(
  accessToken: 'test-token',
  refreshToken: 'test-refresh',
  user: User(
    id: 'ws-admin-1',
    email: 'nora.almansoor@alrashidmotors.ae',
    displayName: 'Nora Al Mansoor',
    platformAdmin: false,
    totpEnabled: false,
  ),
  memberships: <Membership>[
    Membership(
      workshopId: 'ws-1',
      workshopName: 'Al Rashid Motors — Dubai',
      role: Role.workshopAdmin,
    ),
  ],
);

const List<ReferenceRecord> fixtureJobStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'DRAFT',
    labelKey: 'statusDraft',
    tone: 'neutral',
    order: 1,
  ),
  ReferenceRecord(
    code: 'SCHEDULED',
    labelKey: 'statusScheduled',
    tone: 'info',
    order: 2,
  ),
  ReferenceRecord(
    code: 'ASSIGNED',
    labelKey: 'statusAssigned',
    tone: 'info',
    order: 3,
  ),
  ReferenceRecord(
    code: 'IN_PROGRESS',
    labelKey: 'statusInProgress',
    tone: 'info',
    order: 4,
  ),
  ReferenceRecord(
    code: 'PENDING_REVIEW',
    labelKey: 'statusPendingReview',
    tone: 'warning',
    order: 5,
  ),
  ReferenceRecord(
    code: 'APPROVED',
    labelKey: 'statusApproved',
    tone: 'success',
    order: 6,
  ),
  ReferenceRecord(
    code: 'PUBLISHED',
    labelKey: 'statusPublished',
    tone: 'success',
    order: 7,
  ),
  ReferenceRecord(
    code: 'REJECTED',
    labelKey: 'statusRejected',
    tone: 'danger',
    order: 8,
  ),
  ReferenceRecord(
    code: 'CANCELLED',
    labelKey: 'statusCancelled',
    tone: 'neutral',
    order: 9,
  ),
];

const CleanJobCounts fixtureCounts = CleanJobCounts(
  draft: 2,
  scheduled: 4,
  assigned: 3,
  inProgress: 5,
  pendingReview: 3,
  approved: 2,
  published: 18,
  rejected: 1,
  cancelled: 1,
  total: 39,
);

const CleanJobCounts fixtureEmptyCounts = CleanJobCounts(
  draft: 0,
  scheduled: 0,
  assigned: 0,
  inProgress: 0,
  pendingReview: 0,
  approved: 0,
  published: 0,
  rejected: 0,
  cancelled: 0,
  total: 0,
);

JobPage get fixturePendingJobs {
  final now = DateTime.now().toUtc();
  return JobPage(
    items: <CleanJob>[
      CleanJob(
        id: 'job-1',
        reference: 'TR-2026-0412',
        status: 'PENDING_REVIEW',
        reviewStatus: 'PENDING_REVIEW',
        publicationStatus: 'UNPUBLISHED',
        templateVersionId: 'tv-1',
        templateName: 'Comprehensive 120-Point',
        templateVersionNo: 2,
        assignedTechnicianId: 'tech-1',
        assignedTechnicianName: 'Tariq Haddad',
        customerName: 'Khalid Al Ameri',
        customerPhone: '+971501112233',
        customerEmail: null,
        vehicleVin: 'JTMHY7AJ504012345',
        vehicleMake: 'Toyota',
        vehicleModel: 'Land Cruiser',
        vehicleYear: 2023,
        vehiclePlate: 'DXB A 41920',
        odometerValue: 42100,
        odometerUnit: 'KM',
        transmission: 'AUTOMATIC',
        fuelType: 'PETROL',
        preferredLanguage: 'en',
        scheduledAt: '2026-12-08T08:00:00Z',
        startedAt: '2026-12-08T08:15:00Z',
        completedAt: '2026-12-08T10:00:00Z',
        approvedAt: null,
        publishedAt: null,
        cancelledAt: null,
        approvedBy: null,
        cancelledBy: null,
        cancelReason: null,
        score: 78,
        gradeCode: 'B',
        safetyCapApplied: false,
        safetyCapReason: null,
        consentGranted: true,
        createdAt: now.subtract(const Duration(hours: 2)).toIso8601String(),
        updatedAt: now.subtract(const Duration(minutes: 12)).toIso8601String(),
        version: 4,
      ),
      CleanJob(
        id: 'job-2',
        reference: 'TR-2026-0411',
        status: 'PENDING_REVIEW',
        reviewStatus: 'PENDING_REVIEW',
        publicationStatus: 'UNPUBLISHED',
        templateVersionId: 'tv-1',
        templateName: 'Pre-Purchase Inspection',
        templateVersionNo: 1,
        assignedTechnicianId: 'tech-2',
        assignedTechnicianName: 'Omar Farooq',
        customerName: 'Samira Darwish',
        customerPhone: '+971502223344',
        customerEmail: null,
        vehicleVin: 'WBA5A5C50ED123456',
        vehicleMake: 'BMW',
        vehicleModel: '530i',
        vehicleYear: 2022,
        vehiclePlate: 'DXB K 88210',
        odometerValue: 58300,
        odometerUnit: 'KM',
        transmission: 'AUTOMATIC',
        fuelType: 'PETROL',
        preferredLanguage: 'ar',
        scheduledAt: '2026-12-08T06:30:00Z',
        startedAt: '2026-12-08T06:45:00Z',
        completedAt: '2026-12-08T08:30:00Z',
        approvedAt: null,
        publishedAt: null,
        cancelledAt: null,
        approvedBy: null,
        cancelledBy: null,
        cancelReason: null,
        score: 64,
        gradeCode: 'C',
        safetyCapApplied: true,
        safetyCapReason: 'Front brake pad wear',
        consentGranted: true,
        createdAt: now.subtract(const Duration(hours: 3)).toIso8601String(),
        updatedAt: now.subtract(const Duration(minutes: 28)).toIso8601String(),
        version: 3,
      ),
    ],
    page: 0,
    size: 5,
    total: 3,
    totalPages: 1,
  );
}

final WorkshopDashboard fixtureDashboard = WorkshopDashboard(
  days: 14,
  generatedAt: DateTime.now()
      .toUtc()
      .subtract(const Duration(minutes: 6))
      .toIso8601String(),
  today: const DashboardFlow(date: '2026-12-08', created: 4, published: 3),
  previousCreated: 18,
  previousPublished: 14,
  trend: const <DashboardFlow>[
    DashboardFlow(date: '2026-12-03', created: 3, published: 2),
    DashboardFlow(date: '2026-12-04', created: 4, published: 3),
    DashboardFlow(date: '2026-12-05', created: 2, published: 2),
    DashboardFlow(date: '2026-12-06', created: 5, published: 4),
    DashboardFlow(date: '2026-12-07', created: 4, published: 4),
    DashboardFlow(date: '2026-12-08', created: 4, published: 3),
  ],
  turnaround: const DashboardTurnaround(averageMinutes: 142, sampleSize: 18),
  quality: const DashboardQuality(
    averageScore: 84,
    scoredJobs: 18,
    safetyCappedJobs: 2,
    grades: <DashboardGradeCount>[
      DashboardGradeCount(grade: 'A', count: 8),
      DashboardGradeCount(grade: 'B', count: 6),
      DashboardGradeCount(grade: 'C', count: 3),
      DashboardGradeCount(grade: 'D', count: 1),
    ],
  ),
  staff: const DashboardStaff(
    technicians: 5,
    withOpenJobs: 4,
    top: <DashboardStaffLoad>[
      DashboardStaffLoad(
        id: 'tech-1',
        name: 'Tariq Haddad',
        openJobs: 3,
        completed: 9,
      ),
      DashboardStaffLoad(
        id: 'tech-2',
        name: 'Omar Farooq',
        openJobs: 2,
        completed: 6,
      ),
      DashboardStaffLoad(
        id: 'tech-3',
        name: 'Bilal Qureshi',
        openJobs: 1,
        completed: 3,
      ),
    ],
  ),
  customers: const DashboardCustomers(
    served: 16,
    repeat: 4,
    top: <DashboardCustomerLoad>[
      DashboardCustomerLoad(name: 'Gulf Fleet LLC', jobs: 5),
      DashboardCustomerLoad(name: 'Khalid Al Ameri', jobs: 2),
      DashboardCustomerLoad(name: 'Samira Darwish', jobs: 2),
    ],
  ),
  reports: const DashboardReports(
    versions: 21,
    published: 18,
    documents: 18,
    readyDocuments: 17,
    failedDocuments: 1,
    exportBytes: 25794969,
    activeLinks: 12,
    revokedLinks: 2,
  ),
  topTemplates: const <DashboardTemplateUsage>[
    DashboardTemplateUsage(
      templateId: 'tpl-1',
      name: 'Comprehensive 120-Point',
      jobs: 14,
      published: 12,
    ),
    DashboardTemplateUsage(
      templateId: 'tpl-2',
      name: 'Pre-Purchase Inspection',
      jobs: 6,
      published: 5,
    ),
    DashboardTemplateUsage(
      templateId: 'tpl-3',
      name: 'Safety & Brake Check',
      jobs: 2,
      published: 1,
    ),
  ],
  activity: <DashboardActivity>[
    DashboardActivity(
      jobId: 'job-1',
      at: DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: 18))
          .toIso8601String(),
      actor: 'Tariq Haddad',
      fromStatus: 'IN_PROGRESS',
      toStatus: 'PENDING_REVIEW',
      reference: 'TR-2026-0412',
    ),
    DashboardActivity(
      jobId: 'job-9',
      at: DateTime.now()
          .toUtc()
          .subtract(const Duration(hours: 2))
          .toIso8601String(),
      actor: 'Nora Al Mansoor',
      fromStatus: 'APPROVED',
      toStatus: 'PUBLISHED',
      reference: 'TR-2026-0409',
    ),
  ],
);

List<Override> workshopOverrides({
  Session session = fixtureSession,
  CleanJobCounts? counts,
  JobPage? pendingJobs,
  WorkshopDashboard? dashboard,
  Override? countsOverride,
  Override? dashboard14Override,
  Override? jobsOverride,
  Override? notificationsAllOverride,
  Override? notificationsUnreadOverride,
  Override? deliveryReadinessOverride,
  String activeLanguage = 'en',
  bool signedOut = false,
}) {
  final effectiveCounts = counts ?? fixtureCounts;
  final effectivePending = pendingJobs ?? fixturePendingJobs;
  final effectiveDashboard = dashboard ?? fixtureDashboard;
  final pendingKey = cleanJobsKey(size: 5, status: 'PENDING_REVIEW');
  final dispatchKey = cleanJobsKey(page: 0, size: 20, status: '', search: '');

  return <Override>[
    authControllerProvider.overrideWith(
      () => signedOut ? TestSignedOutController() : TestAuthController(session),
    ),
    statusesProvider('job').overrideWith((ref) async => fixtureJobStatuses),
    countsOverride ??
        cleanJobCountsProvider.overrideWith((ref) async => effectiveCounts),
    cleanJobsProvider(pendingKey).overrideWith((ref) async => effectivePending),
    jobsOverride ??
        cleanJobsProvider(dispatchKey)
            .overrideWith((ref) async => effectivePending),
    dashboard14Override ??
        workshopDashboardProvider(14)
            .overrideWith((ref) async => effectiveDashboard),
    workshopDashboardProvider(7)
        .overrideWith((ref) async => effectiveDashboard),
    workshopDashboardProvider(30)
        .overrideWith((ref) async => effectiveDashboard),
    notificationsAllOverride ??
        notificationsProvider(false)
            .overrideWith((ref) async => const <WorkshopNotification>[]),
    notificationsUnreadOverride ??
        notificationsProvider(true)
            .overrideWith((ref) async => const <WorkshopNotification>[]),
    deliveryReadinessOverride ??
        deliveryReadinessProvider.overrideWith(
          (ref) async => throw StateError('delivery readiness not configured'),
        ),
    // L2-02: the bundled locale is seeded from the same activeLanguage the
    // legacy fake below carries, so existing shots keep their language.
    bundledLocaleProvider(adminUiMessageClient).overrideWith(
      () => BundledLocaleController(
        adminUiMessageClient,
        initialCode: activeLanguage,
      ),
    ),
    languageSelectionProvider(adminUiMessageClient).overrideWith(
      () => TestLanguageController(
        UiMessageState(
          activeLanguage: activeLanguage,
          ready: true,
          manifest: const UiMessageManifest(
            defaultLanguage: 'en',
            namespaceVersions: <String, int>{'workshop_admin': 1},
            languages: <UiMessageLanguage>[
              UiMessageLanguage(
                code: 'en',
                direction: 'ltr',
                nativeName: 'English',
              ),
              UiMessageLanguage(
                code: 'ar',
                direction: 'rtl',
                nativeName: 'العربية',
              ),
            ],
          ),
        ),
      ),
    ),
  ];
}
