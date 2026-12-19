/// Workshop job API models.
///
/// All parsing is defensive: missing keys, nulls and numeric/string drift are
/// normalised so an older or partially populated server cannot crash a screen.
library;

import 'dart:convert';

import 'package:domain/domain.dart';

String _string(dynamic value, {String fallback = ''}) =>
    value == null ? fallback : value.toString();

String? _stringOrNull(dynamic value) {
  if (value == null) {
    return null;
  }
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

List<String> _stringListOrEmpty(dynamic value) {
  if (value is! List) {
    return const <String>[];
  }
  return value
      .whereType<String>()
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();
}

int _int(dynamic value, {int fallback = 0}) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

int? _intOrNull(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value.toString());
}

double? _doubleOrNull(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse(value.toString());
}

bool _bool(dynamic value, {bool fallback = false}) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    return value.toLowerCase() == 'true';
  }
  return fallback;
}

List<dynamic> _list(dynamic value) =>
    value is List<dynamic> ? value : const <dynamic>[];

Map<String, dynamic> _map(dynamic value) =>
    value is Map<String, dynamic> ? value : const <String, dynamic>{};

/// One server-computed action for a job.
///
/// `labelKey` resolves through the active UI bundle; `code` selects the dialog
/// or route. Absent until the backend adds `allowedActions` to the payload, so
/// callers keep a code-only fallback matrix.
class JobAction {
  const JobAction({
    required this.code,
    this.labelKey = '',
    this.tone = 'neutral',
    this.dangerous = false,
    this.requiresConsent = false,
  });

  final String code;
  final String labelKey;
  final String tone;
  final bool dangerous;
  final bool requiresConsent;

  factory JobAction.fromJson(Map<String, dynamic> json) => JobAction(
    code: _string(json['code']),
    labelKey: _string(json['labelKey']),
    tone: _string(json['tone']),
    dangerous: _bool(json['dangerous']),
    requiresConsent: _bool(json['requiresConsent']),
  );

  static List<JobAction> parseList(dynamic value) {
    final actions = <JobAction>[];
    for (final item in _list(value)) {
      if (item is Map<String, dynamic>) {
        final action = JobAction.fromJson(item);
        if (action.code.isNotEmpty) actions.add(action);
      }
    }
    return List<JobAction>.unmodifiable(actions);
  }
}

class AvailableTemplate {
  const AvailableTemplate({
    required this.versionId,
    required this.templateId,
    required this.code,
    this.scope = TemplateScope.platform,
    required this.name,
    required this.versionNo,
    required this.itemCount,
  });

  final String versionId;
  final String templateId;
  final String code;
  final TemplateScope scope;
  final String name;
  final int versionNo;
  final int itemCount;

  factory AvailableTemplate.fromJson(Map<String, dynamic> json) =>
      AvailableTemplate(
        versionId: _string(json['versionId']),
        templateId: _string(json['templateId']),
        code: _string(json['code']),
        scope: TemplateScope.fromJson(json['scope']),
        name: _string(json['name'] ?? json['nameEn']),
        versionNo: _int(json['versionNo']),
        itemCount: _int(json['itemCount']),
      );
}

class JobTemplateItem {
  const JobTemplateItem({
    required this.itemVersionId,
    required this.stableCode,
    required this.label,
    required this.categoryId,
    required this.categoryName,
    required this.safetyCritical,
    required this.measurementUnit,
    required this.sortOrder,
  });

  final String itemVersionId;
  final String stableCode;
  final String label;
  final String categoryId;
  final String categoryName;
  final bool safetyCritical;
  final String? measurementUnit;
  final int sortOrder;

  factory JobTemplateItem.fromJson(Map<String, dynamic> json) =>
      JobTemplateItem(
        itemVersionId: _string(json['itemVersionId']),
        stableCode: _string(json['stableCode']),
        label: _string(json['label'] ?? json['labelEn']),
        categoryId: _string(json['categoryId']),
        categoryName: _string(json['categoryName'] ?? json['categoryNameEn']),
        safetyCritical: _bool(json['safetyCritical']),
        measurementUnit: _stringOrNull(json['measurementUnit']),
        sortOrder: _int(json['sortOrder']),
      );
}

class JobTemplateDetail {
  const JobTemplateDetail({
    required this.versionId,
    required this.templateId,
    required this.code,
    required this.name,
    required this.versionNo,
    required this.status,
    required this.items,
  });

  final String versionId;
  final String templateId;
  final String code;
  final String name;
  final int versionNo;
  final String status;
  final List<JobTemplateItem> items;

  factory JobTemplateDetail.fromJson(Map<String, dynamic> json) =>
      JobTemplateDetail(
        versionId: _string(json['versionId']),
        templateId: _string(json['templateId']),
        code: _string(json['code']),
        name: _string(json['name'] ?? json['nameEn']),
        versionNo: _int(json['versionNo']),
        status: _string(json['status']),
        items: _list(json['items'])
            .whereType<Map<String, dynamic>>()
            .map(JobTemplateItem.fromJson)
            .toList(growable: false),
      );
}

class CleanJob {
  const CleanJob({
    required this.id,
    required this.reference,
    required this.status,
    required this.reviewStatus,
    required this.publicationStatus,
    required this.templateVersionId,
    required this.templateName,
    required this.templateVersionNo,
    required this.assignedTechnicianId,
    required this.assignedTechnicianName,
    required this.customerName,
    required this.customerPhone,
    required this.customerEmail,
    required this.vehicleVin,
    required this.vehicleMake,
    required this.vehicleModel,
    required this.vehicleYear,
    required this.vehiclePlate,
    required this.odometerValue,
    required this.odometerUnit,
    required this.transmission,
    required this.fuelType,
    required this.preferredLanguage,
    required this.scheduledAt,
    required this.startedAt,
    required this.completedAt,
    required this.approvedAt,
    required this.publishedAt,
    required this.cancelledAt,
    required this.approvedBy,
    required this.cancelledBy,
    required this.cancelReason,
    required this.score,
    required this.gradeCode,
    required this.safetyCapApplied,
    required this.safetyCapReason,
    required this.consentGranted,
    this.signaturePresent = false,
    this.durationMinutes,
    this.acknowledgedAt,
    this.closedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
    this.allowedActions = const <JobAction>[],
    this.warnings = const <String>[],
    this.source,
    this.createdByName,
  });

  final String? acknowledgedAt;
  final String? closedAt;
  final int? durationMinutes;
  final String id;
  final String reference;
  final String status;
  final String reviewStatus;
  final String publicationStatus;
  final String templateVersionId;
  final String templateName;
  final int? templateVersionNo;
  final String? assignedTechnicianId;
  final String? assignedTechnicianName;
  final String customerName;
  final String? customerPhone;
  final String? customerEmail;
  final String? vehicleVin;
  final String vehicleMake;
  final String vehicleModel;
  final int? vehicleYear;
  final String? vehiclePlate;
  final int? odometerValue;
  final String? odometerUnit;
  final String? transmission;
  final String? fuelType;
  final String? preferredLanguage;
  final String? scheduledAt;
  final String? startedAt;
  final String? completedAt;
  final String? approvedAt;
  final String? publishedAt;
  final String? cancelledAt;
  final String? approvedBy;
  final String? cancelledBy;
  final String? cancelReason;
  final int? score;
  final String? gradeCode;
  final bool safetyCapApplied;
  final String? safetyCapReason;
  final bool consentGranted;
  final bool signaturePresent;
  final String? createdAt;
  final String? updatedAt;
  final int? version;
  final List<JobAction> allowedActions;
  final List<String> warnings;

  /// JC-07: `ADMIN` or `TECHNICIAN` (who created the job); null on old servers.
  final String? source;

  /// JC-07: display name of the job creator when the server serves it.
  final String? createdByName;

  CleanJob copyWith({
    String? id,
    String? reference,
    String? status,
    String? reviewStatus,
    String? publicationStatus,
    String? templateVersionId,
    String? templateName,
    int? templateVersionNo,
    String? assignedTechnicianId,
    String? assignedTechnicianName,
    String? customerName,
    String? customerPhone,
    String? customerEmail,
    String? vehicleVin,
    String? vehicleMake,
    String? vehicleModel,
    int? vehicleYear,
    String? vehiclePlate,
    int? odometerValue,
    String? odometerUnit,
    String? transmission,
    String? fuelType,
    String? preferredLanguage,
    String? scheduledAt,
    String? startedAt,
    String? completedAt,
    String? approvedAt,
    String? publishedAt,
    String? cancelledAt,
    String? approvedBy,
    String? cancelledBy,
    String? cancelReason,
    int? score,
    String? gradeCode,
    bool? safetyCapApplied,
    String? safetyCapReason,
    bool? consentGranted,
    String? createdAt,
    String? updatedAt,
    int? version,
    List<JobAction>? allowedActions,
    List<String>? warnings,
    String? source,
    String? createdByName,
  }) => CleanJob(
    id: id ?? this.id,
    reference: reference ?? this.reference,
    status: status ?? this.status,
    reviewStatus: reviewStatus ?? this.reviewStatus,
    publicationStatus: publicationStatus ?? this.publicationStatus,
    templateVersionId: templateVersionId ?? this.templateVersionId,
    templateName: templateName ?? this.templateName,
    templateVersionNo: templateVersionNo ?? this.templateVersionNo,
    assignedTechnicianId: assignedTechnicianId ?? this.assignedTechnicianId,
    assignedTechnicianName:
        assignedTechnicianName ?? this.assignedTechnicianName,
    customerName: customerName ?? this.customerName,
    customerPhone: customerPhone ?? this.customerPhone,
    customerEmail: customerEmail ?? this.customerEmail,
    vehicleVin: vehicleVin ?? this.vehicleVin,
    vehicleMake: vehicleMake ?? this.vehicleMake,
    vehicleModel: vehicleModel ?? this.vehicleModel,
    vehicleYear: vehicleYear ?? this.vehicleYear,
    vehiclePlate: vehiclePlate ?? this.vehiclePlate,
    odometerValue: odometerValue ?? this.odometerValue,
    odometerUnit: odometerUnit ?? this.odometerUnit,
    transmission: transmission ?? this.transmission,
    fuelType: fuelType ?? this.fuelType,
    preferredLanguage: preferredLanguage ?? this.preferredLanguage,
    scheduledAt: scheduledAt ?? this.scheduledAt,
    startedAt: startedAt ?? this.startedAt,
    completedAt: completedAt ?? this.completedAt,
    approvedAt: approvedAt ?? this.approvedAt,
    publishedAt: publishedAt ?? this.publishedAt,
    cancelledAt: cancelledAt ?? this.cancelledAt,
    approvedBy: approvedBy ?? this.approvedBy,
    cancelledBy: cancelledBy ?? this.cancelledBy,
    cancelReason: cancelReason ?? this.cancelReason,
    score: score ?? this.score,
    gradeCode: gradeCode ?? this.gradeCode,
    safetyCapApplied: safetyCapApplied ?? this.safetyCapApplied,
    safetyCapReason: safetyCapReason ?? this.safetyCapReason,
    consentGranted: consentGranted ?? this.consentGranted,
    signaturePresent: signaturePresent,
    durationMinutes: durationMinutes,
    acknowledgedAt: acknowledgedAt,
    closedAt: closedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    version: version ?? this.version,
    allowedActions: allowedActions ?? this.allowedActions,
    warnings: warnings ?? this.warnings,
    source: source ?? this.source,
    createdByName: createdByName ?? this.createdByName,
  );

  factory CleanJob.fromJson(Map<String, dynamic> json) => CleanJob(
    id: _string(json['id']),
    reference: _string(json['reference']),
    status: _string(json['status']),
    reviewStatus: _string(json['reviewStatus']),
    publicationStatus: _string(json['publicationStatus']),
    templateVersionId: _string(json['templateVersionId']),
    templateName: _string(json['templateName'] ?? json['templateNameEn']),
    templateVersionNo: _intOrNull(json['templateVersionNo']),
    assignedTechnicianId: _stringOrNull(json['assignedTechnicianId']),
    assignedTechnicianName: _stringOrNull(json['assignedTechnicianName']),
    customerName: _string(json['customerName']),
    customerPhone: _stringOrNull(json['customerPhone']),
    customerEmail: _stringOrNull(json['customerEmail']),
    vehicleVin: _stringOrNull(json['vehicleVin']),
    vehicleMake: _string(json['vehicleMake']),
    vehicleModel: _string(json['vehicleModel']),
    vehicleYear: _intOrNull(json['vehicleYear']),
    vehiclePlate: _stringOrNull(json['vehiclePlate']),
    odometerValue: _intOrNull(json['odometerValue']),
    odometerUnit: _stringOrNull(json['odometerUnit']),
    transmission: _stringOrNull(json['transmission']),
    fuelType: _stringOrNull(json['fuelType']),
    preferredLanguage: _stringOrNull(json['preferredLanguage']),
    scheduledAt: _stringOrNull(json['scheduledAt']),
    startedAt: _stringOrNull(json['startedAt']),
    completedAt: _stringOrNull(json['completedAt']),
    approvedAt: _stringOrNull(json['approvedAt']),
    publishedAt: _stringOrNull(json['publishedAt']),
    cancelledAt: _stringOrNull(json['cancelledAt']),
    approvedBy: _stringOrNull(json['approvedBy']),
    cancelledBy: _stringOrNull(json['cancelledBy']),
    cancelReason: _stringOrNull(json['cancelReason']),
    score: _intOrNull(json['score']),
    gradeCode: _stringOrNull(json['gradeCode']),
    safetyCapApplied: _bool(json['safetyCapApplied']),
    safetyCapReason: _stringOrNull(json['safetyCapReason']),
    consentGranted: _bool(json['consentGranted']),
    signaturePresent: _bool(json['signaturePresent']),
    durationMinutes: _intOrNull(json['durationMinutes']),
    acknowledgedAt: _stringOrNull(json['acknowledgedAt']),
    closedAt: _stringOrNull(json['closedAt']),
    createdAt: _stringOrNull(json['createdAt']),
    updatedAt: _stringOrNull(json['updatedAt']),
    version: _intOrNull(json['version']),
    allowedActions: JobAction.parseList(json['allowedActions']),
    warnings: _stringListOrEmpty(json['warnings']),
    source: _stringOrNull(json['source']),
    createdByName: _stringOrNull(json['createdByName']),
  );
}

class JobPage {
  const JobPage({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
    required this.totalPages,
  });

  final List<CleanJob> items;
  final int page;
  final int size;
  final int total;
  final int totalPages;

  factory JobPage.fromJson(Map<String, dynamic> json) => JobPage(
    items: _list(json['items'])
        .whereType<Map<String, dynamic>>()
        .map(CleanJob.fromJson)
        .toList(growable: false),
    page: _int(json['page']),
    size: _int(json['size']),
    total: _int(json['total']),
    totalPages: _int(json['totalPages']),
  );
}

class CleanJobCounts {
  const CleanJobCounts({
    required this.draft,
    required this.scheduled,
    required this.assigned,
    required this.inProgress,
    required this.pendingReview,
    required this.approved,
    required this.published,
    required this.rejected,
    required this.cancelled,
    required this.total,
    this.closed = 0,
  });

  final int draft;
  final int scheduled;
  final int assigned;
  final int inProgress;
  final int pendingReview;
  final int approved;
  final int published;
  final int rejected;
  final int cancelled;
  final int total;
  final int closed;

  factory CleanJobCounts.fromJson(Map<String, dynamic> json) => CleanJobCounts(
    draft: _int(json['draft']),
    scheduled: _int(json['scheduled']),
    assigned: _int(json['assigned']),
    inProgress: _int(json['inProgress']),
    pendingReview: _int(json['pendingReview']),
    approved: _int(json['approved']),
    published: _int(json['published']),
    rejected: _int(json['rejected']),
    cancelled: _int(json['cancelled']),
    total: _int(json['total']),
    closed: _int(json['closed']),
  );
}

class JobAssignment {
  const JobAssignment({
    required this.id,
    required this.technicianId,
    required this.assignedBy,
    required this.assignedAt,
    required this.unassignedAt,
    required this.reason,
    this.endReason,
  });

  final String id;
  final String technicianId;
  final String? assignedBy;
  final String? assignedAt;
  final String? unassignedAt;
  final String? reason;
  final String? endReason;

  factory JobAssignment.fromJson(Map<String, dynamic> json) => JobAssignment(
    id: _string(json['id']),
    technicianId: _string(json['technicianId']),
    assignedBy: _stringOrNull(json['assignedBy']),
    assignedAt: _stringOrNull(json['assignedAt']),
    unassignedAt: _stringOrNull(json['unassignedAt']),
    reason: _stringOrNull(json['reason']),
    endReason: _stringOrNull(json['endReason']),
  );
}

class JobHistoryEvent {
  const JobHistoryEvent({
    required this.fromStatus,
    required this.toStatus,
    required this.actorName,
    required this.occurredAt,
    required this.reason,
  });
  final String? fromStatus;
  final String toStatus;
  final String? actorName;
  final String? occurredAt;
  final String? reason;
  factory JobHistoryEvent.fromJson(Map<String, dynamic> json) =>
      JobHistoryEvent(
        fromStatus: _stringOrNull(json['fromStatus']),
        toStatus: _string(json['toStatus']),
        actorName: _stringOrNull(json['actorName']),
        occurredAt: _stringOrNull(json['occurredAt']),
        reason: _stringOrNull(json['reason']),
      );
}

Map<String, dynamic> _reviewIssueValues(dynamic raw) {
  dynamic value = raw;
  if (value is String) {
    try {
      value = jsonDecode(value);
    } on FormatException {
      return {};
    }
  }
  if (value is Map) return Map<String, dynamic>.from(value);
  if (value is List) {
    final result = <String, dynamic>{};
    for (final entry in value.whereType<Map>()) {
      final key = [
        entry['fieldCode'],
        entry['valueIndex'],
      ].where((v) => v != null && v.toString().isNotEmpty).join(' / ');
      final fieldValue =
          entry['optionValueCode'] ??
          entry['numericValue'] ??
          entry['textValue'];
      result[key] = [
        fieldValue,
        entry['unitCode'],
      ].where((v) => v != null).join(' ');
    }
    return result;
  }
  return {};
}

class ReviewFinding {
  const ReviewFinding({
    required this.itemVersionId,
    required this.stableCode,
    required this.label,
    required this.resultCode,
    required this.score,
    required this.evidencePhotos,
    required this.evidenceVideos,
    this.evidenceDocuments = const <dynamic>[],
    required this.signaturePresent,
    required this.completedAt,
    required this.issueValues,
    this.notesEn,
    this.notesAr,
  });

  final String? notesEn;
  final String? notesAr;
  final String itemVersionId;
  final String stableCode;
  final String label;
  final String? resultCode;
  final int? score;
  final List<dynamic> evidencePhotos;
  final List<dynamic> evidenceVideos;

  /// DOCUMENT evidence (PDFs, scanned images). Workshop-visible supporting
  /// evidence; the customer report only lists shared documents (R2-02).
  final List<dynamic> evidenceDocuments;
  final bool signaturePresent;
  final String? completedAt;
  final Map<String, dynamic> issueValues;

  factory ReviewFinding.fromJson(Map<String, dynamic> json) => ReviewFinding(
    notesEn: _stringOrNull(json['notesEn']),
    notesAr: _stringOrNull(json['notesAr']),
    itemVersionId: _string(json['itemVersionId']),
    stableCode: _string(json['stableCode']),
    label: _string(json['label'] ?? json['labelEn']),
    resultCode: _stringOrNull(json['resultCode']),
    score: _intOrNull(json['score']),
    evidencePhotos: json['evidence'] is List
        ? _list(json['evidence'])
              .where((e) => e is Map && e['type'] == 'PHOTO')
              .toList()
        : _list(json['evidencePhotos']),
    evidenceVideos: json['evidence'] is List
        ? _list(json['evidence'])
              .where((e) => e is Map && e['type'] == 'VIDEO')
              .toList()
        : _list(json['evidenceVideos']),
    evidenceDocuments: json['evidence'] is List
        ? _list(json['evidence'])
              .where((e) => e is Map && e['type'] == 'DOCUMENT')
              .toList()
        : _list(json['evidenceDocuments']),
    signaturePresent: _bool(json['signaturePresent']),
    completedAt: _stringOrNull(json['completedAt']),
    issueValues: _reviewIssueValues(
      json['issueValues'] ?? json['issueValuesJson'],
    ),
  );
}

class JobReview {
  const JobReview({
    required this.jobId,
    required this.status,
    required this.itemsAssessed,
    required this.itemsTotal,
    required this.scorePreview,
    required this.gradePreview,
    required this.safetyCapPreview,
    required this.findings,
    this.allowedActions = const <JobAction>[],
  });

  final String jobId;
  final String status;
  final int itemsAssessed;
  final int itemsTotal;
  final double? scorePreview;
  final String? gradePreview;
  final String? safetyCapPreview;
  final List<ReviewFinding> findings;
  final List<JobAction> allowedActions;

  factory JobReview.fromJson(Map<String, dynamic> json) => JobReview(
    jobId: _string(json['jobId']),
    status: _string(json['status']),
    itemsAssessed: _int(json['itemsAssessed']),
    itemsTotal: _int(json['itemsTotal']),
    scorePreview: _doubleOrNull(json['scorePreview']),
    gradePreview: _stringOrNull(json['gradePreview']),
    safetyCapPreview: _stringOrNull(json['safetyCapPreview']),
    allowedActions: JobAction.parseList(json['allowedActions']),
    findings: _list(json['findings'])
        .whereType<Map<String, dynamic>>()
        .map(ReviewFinding.fromJson)
        .toList(growable: false),
  );
}

class ChecklistEntry {
  const ChecklistEntry({
    required this.code,
    required this.passed,
    required this.messageEn,
    required this.messageAr,
  });

  final String code;
  final bool passed;
  final String messageEn;
  final String messageAr;

  factory ChecklistEntry.fromJson(Map<String, dynamic> json) => ChecklistEntry(
    code: _string(json['code']),
    passed: _bool(json['passed']),
    messageEn: _string(json['messageEn']),
    messageAr: _string(json['messageAr']),
  );
}

class PublishChecklist {
  const PublishChecklist({
    required this.jobId,
    required this.ready,
    required this.items,
    required this.itemsAssessed,
    required this.itemsTotal,
    required this.score,
    required this.gradeCode,
    required this.safetyCapApplied,
    required this.safetyCapReason,
    required this.consentGranted,
    required this.signaturePresent,
    required this.documentsReady,
    this.allowedActions = const <JobAction>[],
  });

  final String jobId;
  final bool ready;
  final List<ChecklistEntry> items;
  final int itemsAssessed;
  final int itemsTotal;
  final double? score;
  final String? gradeCode;
  final bool safetyCapApplied;
  final String? safetyCapReason;
  final bool consentGranted;
  final bool signaturePresent;
  final bool documentsReady;
  final List<JobAction> allowedActions;

  factory PublishChecklist.fromJson(Map<String, dynamic> json) =>
      PublishChecklist(
        jobId: _string(json['jobId']),
        ready: _bool(json['ready']),
        items: _list(json['items'])
            .whereType<Map<String, dynamic>>()
            .map(ChecklistEntry.fromJson)
            .toList(growable: false),
        itemsAssessed: _int(json['itemsAssessed']),
        itemsTotal: _int(json['itemsTotal']),
        score: _doubleOrNull(json['score']),
        gradeCode: _stringOrNull(json['gradeCode']),
        safetyCapApplied: _bool(json['safetyCapApplied']),
        safetyCapReason: _stringOrNull(json['safetyCapReason']),
        consentGranted: _bool(json['consentGranted']),
        signaturePresent: _bool(json['signaturePresent']),
        documentsReady: _bool(json['documentsReady']),
        allowedActions: JobAction.parseList(json['allowedActions']),
      );
}

class PublicLink {
  const PublicLink({
    required this.jobId,
    required this.status,
    required this.publicUrl,
    required this.token,
    required this.qrUrl,
    required this.pdfDownloadEnabled,
    required this.activatedAt,
    required this.revokedAt,
    required this.revocationReason,
  });

  final String jobId;
  final String status;
  final String? publicUrl;
  final String? token;
  final String? qrUrl;
  final bool pdfDownloadEnabled;
  final String? activatedAt;
  final String? revokedAt;
  final String? revocationReason;

  PublicLink copyWith({
    String? jobId,
    String? status,
    String? publicUrl,
    String? token,
    String? qrUrl,
    bool? pdfDownloadEnabled,
    String? activatedAt,
    String? revokedAt,
    String? revocationReason,
  }) => PublicLink(
    jobId: jobId ?? this.jobId,
    status: status ?? this.status,
    publicUrl: publicUrl ?? this.publicUrl,
    token: token ?? this.token,
    qrUrl: qrUrl ?? this.qrUrl,
    pdfDownloadEnabled: pdfDownloadEnabled ?? this.pdfDownloadEnabled,
    activatedAt: activatedAt ?? this.activatedAt,
    revokedAt: revokedAt ?? this.revokedAt,
    revocationReason: revocationReason ?? this.revocationReason,
  );

  factory PublicLink.fromJson(Map<String, dynamic> json) => PublicLink(
    jobId: _string(json['jobId']),
    status: _string(json['status']),
    publicUrl: _stringOrNull(json['publicUrl']),
    token: _stringOrNull(json['token']),
    qrUrl: _stringOrNull(json['qrUrl']),
    pdfDownloadEnabled: _bool(json['pdfDownloadEnabled']),
    activatedAt: _stringOrNull(json['activatedAt']),
    revokedAt: _stringOrNull(json['revokedAt']),
    revocationReason: _stringOrNull(json['revocationReason']),
  );
}

class JobDocument {
  const JobDocument({
    required this.id,
    required this.documentTypeCode,
    required this.nameEn,
    required this.nameAr,
    required this.language,
    required this.status,
    required this.bytes,
    required this.generatedAt,
    required this.error,
    required this.downloadUrl,
  });

  final String id;
  final String documentTypeCode;
  final String nameEn;
  final String nameAr;
  final String language;
  final String status;

  /// `null` when the server did not send a size. A missing value is never
  /// defaulted to zero (G-J23): the UI renders `—` instead.
  final int? bytes;
  final String? generatedAt;
  final String? error;
  final String? downloadUrl;

  factory JobDocument.fromJson(Map<String, dynamic> json) => JobDocument(
    id: _string(json['id']),
    documentTypeCode: _string(json['documentTypeCode']),
    nameEn: _string(json['nameEn']),
    nameAr: _string(json['nameAr']),
    language: _string(json['language']),
    status: _string(json['status']),
    bytes: _intOrNull(json['bytes']),
    generatedAt: _stringOrNull(json['generatedAt']),
    error: _stringOrNull(json['error']),
    downloadUrl: _stringOrNull(json['downloadUrl']),
  );
}

class WorkshopNotification {
  const WorkshopNotification({
    required this.id,
    required this.type,
    required this.payloadJson,
    required this.readAt,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String? payloadJson;
  final String? readAt;
  final String? createdAt;

  bool get isRead => readAt != null && readAt!.isNotEmpty;

  factory WorkshopNotification.fromJson(Map<String, dynamic> json) =>
      WorkshopNotification(
        id: _string(json['id']),
        type: _string(json['type']),
        payloadJson: _stringOrNull(json['payloadJson']),
        readAt: _stringOrNull(json['readAt']),
        createdAt: _stringOrNull(json['createdAt']),
      );
}

/// Request body for `POST /workshop/jobs`.
class NewCleanJob {
  const NewCleanJob({
    required this.templateVersionId,
    required this.customerName,
    required this.customerPhone,
    this.customerEmail,
    this.vehicleVin,
    required this.vehicleMake,
    required this.vehicleModel,
    this.vehicleYear,
    this.vehiclePlate,
    this.odometerValue,
    this.odometerUnit,
    this.transmission,
    this.fuelType,
    this.preferredLanguage,
    this.scheduledAt,
    this.assignedTechnicianId,
    this.consentGranted = false,
    this.idempotencyKey,
    this.durationMinutes,
  });

  final int? durationMinutes;
  final String? idempotencyKey;
  final String templateVersionId;
  final String customerName;
  final String customerPhone;
  final String? customerEmail;
  final String? vehicleVin;
  final String vehicleMake;
  final String vehicleModel;
  final int? vehicleYear;
  final String? vehiclePlate;
  final int? odometerValue;
  final String? odometerUnit;
  final String? transmission;
  final String? fuelType;
  final String? preferredLanguage;
  final String? scheduledAt;
  final String? assignedTechnicianId;

  /// Recorded at creation when the operator grants public-link consent.
  final bool consentGranted;

  Map<String, dynamic> toJson() => {
    'durationMinutes': durationMinutes,
    'templateVersionId': templateVersionId,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'customerEmail': customerEmail,
    'vehicleVin': vehicleVin,
    'vehicleMake': vehicleMake,
    'vehicleModel': vehicleModel,
    'vehicleYear': vehicleYear,
    'vehiclePlate': vehiclePlate,
    'odometerValue': odometerValue,
    'odometerUnit': odometerUnit,
    'transmission': transmission,
    'fuelType': fuelType,
    'preferredLanguage': preferredLanguage,
    'scheduledAt': scheduledAt,
    'assignedTechnicianId': assignedTechnicianId,
    'consentGranted': consentGranted,
  };
}

/// Request body for `PUT /workshop/jobs/{id}`.
class UpdateCleanJob {
  const UpdateCleanJob({
    required this.customerName,
    required this.customerPhone,
    this.customerEmail,
    this.vehicleVin,
    required this.vehicleMake,
    required this.vehicleModel,
    this.vehicleYear,
    this.vehiclePlate,
    this.odometerValue,
    this.odometerUnit,
    this.transmission,
    this.fuelType,
    this.preferredLanguage,
    this.version,
  });

  final String customerName;
  final String customerPhone;
  final String? customerEmail;
  final String? vehicleVin;
  final String vehicleMake;
  final String vehicleModel;
  final int? vehicleYear;
  final String? vehiclePlate;
  final int? odometerValue;
  final String? odometerUnit;
  final String? transmission;
  final String? fuelType;
  final String? preferredLanguage;
  final int? version;

  Map<String, dynamic> toJson() => {
    'customerName': customerName,
    'customerPhone': customerPhone,
    'customerEmail': customerEmail,
    'vehicleVin': vehicleVin,
    'vehicleMake': vehicleMake,
    'vehicleModel': vehicleModel,
    'vehicleYear': vehicleYear,
    'vehiclePlate': vehiclePlate,
    'odometerValue': odometerValue,
    'odometerUnit': odometerUnit,
    'transmission': transmission,
    'fuelType': fuelType,
    'preferredLanguage': preferredLanguage,
    'version': version,
  };
}

// ---------------------------------------------------------------------------
// Dashboard insights
// ---------------------------------------------------------------------------

class DashboardFlow {
  const DashboardFlow({
    required this.date,
    required this.created,
    required this.published,
  });

  final String date;
  final int created;
  final int published;

  DateTime? get day => DateTime.tryParse(date);

  factory DashboardFlow.fromJson(Map<String, dynamic> json) => DashboardFlow(
    date: _string(json['date']),
    created: _int(json['created']),
    published: _int(json['published']),
  );
}

class DashboardTurnaround {
  const DashboardTurnaround({
    required this.averageMinutes,
    required this.sampleSize,
  });

  final int? averageMinutes;
  final int sampleSize;

  factory DashboardTurnaround.fromJson(Map<String, dynamic> json) =>
      DashboardTurnaround(
        averageMinutes: json['averageMinutes'] == null
            ? null
            : _int(json['averageMinutes']),
        sampleSize: _int(json['sampleSize']),
      );
}

class DashboardGradeCount {
  const DashboardGradeCount({required this.grade, required this.count});

  final String grade;
  final int count;

  factory DashboardGradeCount.fromJson(Map<String, dynamic> json) =>
      DashboardGradeCount(
        grade: _string(json['grade']),
        count: _int(json['count']),
      );
}

class DashboardQuality {
  const DashboardQuality({
    required this.averageScore,
    required this.scoredJobs,
    this.safetyCappedJobs = 0,
    this.grades = const <DashboardGradeCount>[],
  });

  final int? averageScore;
  final int scoredJobs;
  final int safetyCappedJobs;
  final List<DashboardGradeCount> grades;

  factory DashboardQuality.fromJson(Map<String, dynamic> json) =>
      DashboardQuality(
        averageScore: json['averageScore'] == null
            ? null
            : _int(json['averageScore']),
        scoredJobs: _int(json['scoredJobs']),
        safetyCappedJobs: _int(json['safetyCappedJobs']),
        grades: _list(json['grades'])
            .whereType<Map<String, dynamic>>()
            .map(DashboardGradeCount.fromJson)
            .toList(growable: false),
      );
}

class DashboardTemplateUsage {
  const DashboardTemplateUsage({
    required this.templateId,
    required this.name,
    required this.jobs,
    required this.published,
  });

  final String templateId;
  final String name;
  final int jobs;
  final int published;

  factory DashboardTemplateUsage.fromJson(Map<String, dynamic> json) =>
      DashboardTemplateUsage(
        templateId: _string(json['templateId']),
        name: _string(json['name']),
        jobs: _int(json['jobs']),
        published: _int(json['published']),
      );
}

class DashboardStaffLoad {
  const DashboardStaffLoad({
    required this.id,
    required this.name,
    required this.openJobs,
    required this.completed,
  });

  final String id;
  final String name;
  final int openJobs;
  final int completed;

  factory DashboardStaffLoad.fromJson(Map<String, dynamic> json) =>
      DashboardStaffLoad(
        id: _string(json['id']),
        name: _string(json['name']),
        openJobs: _int(json['openJobs']),
        completed: _int(json['completed']),
      );
}

class DashboardStaff {
  const DashboardStaff({
    required this.technicians,
    required this.withOpenJobs,
    required this.top,
  });

  final int technicians;
  final int withOpenJobs;
  final List<DashboardStaffLoad> top;

  factory DashboardStaff.fromJson(Map<String, dynamic> json) => DashboardStaff(
    technicians: _int(json['technicians']),
    withOpenJobs: _int(json['withOpenJobs']),
    top: _list(json['top'])
        .whereType<Map<String, dynamic>>()
        .map(DashboardStaffLoad.fromJson)
        .toList(growable: false),
  );
}

class DashboardCustomerLoad {
  const DashboardCustomerLoad({required this.name, required this.jobs});

  final String name;
  final int jobs;

  factory DashboardCustomerLoad.fromJson(Map<String, dynamic> json) =>
      DashboardCustomerLoad(
        name: _string(json['name']),
        jobs: _int(json['jobs']),
      );
}

class DashboardCustomers {
  const DashboardCustomers({
    required this.served,
    required this.repeat,
    required this.top,
  });

  final int served;
  final int repeat;
  final List<DashboardCustomerLoad> top;

  factory DashboardCustomers.fromJson(Map<String, dynamic> json) =>
      DashboardCustomers(
        served: _int(json['served']),
        repeat: _int(json['repeat']),
        top: _list(json['top'])
            .whereType<Map<String, dynamic>>()
            .map(DashboardCustomerLoad.fromJson)
            .toList(growable: false),
      );
}

class DashboardReports {
  const DashboardReports({
    required this.versions,
    required this.published,
    required this.documents,
    required this.readyDocuments,
    required this.failedDocuments,
    required this.exportBytes,
    required this.activeLinks,
    required this.revokedLinks,
  });

  final int versions;
  final int published;
  final int documents;
  final int readyDocuments;
  final int failedDocuments;
  final int exportBytes;
  final int activeLinks;
  final int revokedLinks;

  factory DashboardReports.fromJson(Map<String, dynamic> json) =>
      DashboardReports(
        versions: _int(json['versions']),
        published: _int(json['published']),
        documents: _int(json['documents']),
        readyDocuments: _int(json['readyDocuments']),
        failedDocuments: _int(json['failedDocuments']),
        exportBytes: _int(json['exportBytes']),
        activeLinks: _int(json['activeLinks']),
        revokedLinks: _int(json['revokedLinks']),
      );
}

class DashboardActivity {
  const DashboardActivity({
    required this.jobId,
    required this.at,
    required this.actor,
    required this.fromStatus,
    required this.toStatus,
    required this.reference,
  });

  final String jobId;
  final String? at;
  final String? actor;
  final String fromStatus;
  final String toStatus;
  final String reference;

  DateTime? get occurredAt => at == null ? null : DateTime.tryParse(at!);

  factory DashboardActivity.fromJson(Map<String, dynamic> json) =>
      DashboardActivity(
        jobId: _string(json['jobId']),
        at: _stringOrNull(json['at']),
        actor: _stringOrNull(json['actor']),
        fromStatus: _string(json['fromStatus']),
        toStatus: _string(json['toStatus']),
        reference: _string(json['reference']),
      );
}

class WorkshopDashboard {
  const WorkshopDashboard({
    required this.days,
    required this.generatedAt,
    required this.today,
    this.previousCreated = 0,
    this.previousPublished = 0,
    required this.trend,
    required this.turnaround,
    required this.quality,
    required this.staff,
    required this.customers,
    required this.reports,
    this.topTemplates = const <DashboardTemplateUsage>[],
    required this.activity,
  });

  final int days;
  final String generatedAt;
  final DashboardFlow today;
  final int previousCreated;
  final int previousPublished;
  final List<DashboardFlow> trend;
  final DashboardTurnaround turnaround;
  final DashboardQuality quality;
  final DashboardStaff staff;
  final DashboardCustomers customers;
  final DashboardReports reports;
  final List<DashboardTemplateUsage> topTemplates;
  final List<DashboardActivity> activity;

  factory WorkshopDashboard.fromJson(Map<String, dynamic> json) =>
      WorkshopDashboard(
        days: _int(json['days']),
        generatedAt: _string(json['generatedAt']),
        today: DashboardFlow.fromJson(_map(json['today'])),
        previousCreated: _int(json['previousCreated']),
        previousPublished: _int(json['previousPublished']),
        trend: _list(json['trend'])
            .whereType<Map<String, dynamic>>()
            .map(DashboardFlow.fromJson)
            .toList(growable: false),
        turnaround: DashboardTurnaround.fromJson(_map(json['turnaround'])),
        quality: DashboardQuality.fromJson(_map(json['quality'])),
        staff: DashboardStaff.fromJson(_map(json['staff'])),
        customers: DashboardCustomers.fromJson(_map(json['customers'])),
        reports: DashboardReports.fromJson(_map(json['reports'])),
        topTemplates: _list(json['topTemplates'])
            .whereType<Map<String, dynamic>>()
            .map(DashboardTemplateUsage.fromJson)
            .toList(growable: false),
        activity: _list(json['activity'])
            .whereType<Map<String, dynamic>>()
            .map(DashboardActivity.fromJson)
            .toList(growable: false),
      );
}

class SubmissionRevision {
  const SubmissionRevision({
    required this.revision,
    required this.hash,
    required this.submittedAt,
    required this.score,
    required this.grade,
    required this.findings,
  });
  final int revision;
  final String hash;
  final String submittedAt;
  final int? score;
  final String? grade;
  final List<Map<String, dynamic>> findings;
  factory SubmissionRevision.fromJson(Map<String, dynamic> json) {
    final score = json['score'] as Map? ?? const {};
    return SubmissionRevision(
      revision: (json['revision'] as num).toInt(),
      hash: _string(json['snapshotHash']),
      submittedAt: _string(json['submittedAt']),
      score: (score['score'] as num?)?.toInt(),
      grade: score['grade'] as String?,
      findings: (json['findings'] as List? ?? const [])
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(),
    );
  }
}
