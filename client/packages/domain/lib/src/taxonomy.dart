/// M2-02 canonical status mirrors (hand-synced).
///
/// These sets must stay identical to the server constants in
/// `shared/taxonomy/*Statuses.java`; the sync is pinned by
/// `taxonomy_mirror_test.dart` (packages/auth) on the client and
/// `TaxonomyVocabularyTest` on the server. Harvested from the schema
/// CHECK constraints and the status values server code assigns —
/// never invent a new status without adding it to both sides.
///
/// Job axis note (X-G3/X-G4): decline is encoded as
/// `assignment_status = DECLINED` (not a job status) and acknowledge
/// is an `acknowledged_at` stamp on APPROVED/PUBLISHED jobs (not a
/// status). COMPLETED is never a job status server-side — it is the
/// assessment_state — so it is deliberately absent here (X-G2).
class JobStatuses {
  JobStatuses._();

  static const String draft = 'DRAFT';
  static const String scheduled = 'SCHEDULED';
  static const String assigned = 'ASSIGNED';
  static const String inProgress = 'IN_PROGRESS';
  static const String pendingReview = 'PENDING_REVIEW';
  static const String approved = 'APPROVED';
  static const String published = 'PUBLISHED';
  static const String rejected = 'REJECTED';
  static const String cancelled = 'CANCELLED';
  static const String closed = 'CLOSED';

  static const List<String> all = <String>[
    draft,
    scheduled,
    assigned,
    inProgress,
    pendingReview,
    approved,
    published,
    rejected,
    cancelled,
    closed,
  ];
}

/// Mirror of server TemplateStatuses (template + version axes, V100).
class TemplateStatuses {
  TemplateStatuses._();

  static const String active = 'ACTIVE';
  static const String draft = 'DRAFT';
  static const String pendingApproval = 'PENDING_APPROVAL';
  static const String published = 'PUBLISHED';
  static const String retired = 'RETIRED';

  static const List<String> all = <String>[
    active,
    draft,
    pendingApproval,
    published,
    retired,
  ];
}

/// Mirror of server ReportStatuses (generation-job axis V10 plus the
/// clean document-axis PENDING, V105).
class ReportStatuses {
  ReportStatuses._();

  static const String queued = 'QUEUED';
  static const String pending = 'PENDING';
  static const String generating = 'GENERATING';
  static const String ready = 'READY';
  static const String failed = 'FAILED';

  static const List<String> all = <String>[
    queued,
    pending,
    generating,
    ready,
    failed,
  ];
}

/// Mirror of server LinkStatuses (clean V105 plus legacy
/// PENDING_CONSENT, V10).
class LinkStatuses {
  LinkStatuses._();

  static const String pending = 'PENDING';
  static const String pendingConsent = 'PENDING_CONSENT';
  static const String active = 'ACTIVE';
  static const String revoked = 'REVOKED';

  static const List<String> all = <String>[
    pending,
    pendingConsent,
    active,
    revoked,
  ];
}

/// Mirror of server DeliveryStatuses (values delivery code assigns;
/// SENDING is CHECK-only and deliberately excluded).
class DeliveryStatuses {
  DeliveryStatuses._();

  static const String queued = 'QUEUED';
  static const String sent = 'SENT';
  static const String delivered = 'DELIVERED';
  static const String failed = 'FAILED';
  static const String retryPending = 'RETRY_PENDING';
  static const String deadLetter = 'DEAD_LETTER';

  static const List<String> all = <String>[
    queued,
    sent,
    delivered,
    failed,
    retryPending,
    deadLetter,
  ];
}
