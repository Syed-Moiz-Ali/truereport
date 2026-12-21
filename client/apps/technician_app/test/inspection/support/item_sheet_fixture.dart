import 'package:technician_app/src/inspection_models.dart';

import '../../support/fixtures.dart' as fixtures;

const IssueField itemSheetSeverityField = IssueField(
  fieldCode: 'SEVERITY',
  labelEn: 'Severity',
  labelAr: 'الشدة',
  inputType: 'SELECT',
  optionSetCode: null,
  allowedOptionCodes: [],
  required: false,
  requiredForStatuses: ['DEFECT_FOUND'],
  minValue: null,
  maxValue: null,
  decimalPlaces: null,
  unitSetCode: null,
  dependsOnFieldCode: null,
  dependsOnValueCode: null,
  allowMultiple: false,
  allowFreeText: false,
  sortOrder: 1,
  options: [
    IssueOption(code: 'MINOR', labelEn: 'Minor', labelAr: 'طفيف', sortOrder: 1),
    IssueOption(code: 'MAJOR', labelEn: 'Major', labelAr: 'كبير', sortOrder: 2),
    IssueOption(
      code: 'SAFETY_CRITICAL',
      labelEn: 'Safety critical',
      labelAr: 'حرج للسلامة',
      sortOrder: 3,
    ),
  ],
);

Assessment itemSheetSavedDefectAssessment({
  String severityCode = 'MAJOR',
  List<IssueValue>? issueValues,
  String? notesEn,
  String resultCode = 'DEFECT_FOUND',
  String? reasonCode,
  String? scoreOverrideReason,
}) {
  return Assessment(
    id: 'a-1',
    itemCode: 'AC_COOLING',
    itemVersionId: 'iv-1',
    resultCode: resultCode,
    severityCode: severityCode,
    score: 30,
    suggestedResultCode: null,
    suggestedScore: null,
    bandResultCode: null,
    state: 'SAVED',
    clientRevision: 1,
    serverRevision: 1,
    notesEn: notesEn,
    notesAr: null,
    reasonCode: reasonCode,
    version: 1,
    issueValues:
        issueValues ??
        [
          IssueValue(
            fieldCode: 'SEVERITY',
            valueIndex: null,
            optionValueCode: severityCode,
            numericValue: null,
            unitCode: null,
            textValue: null,
          ),
          const IssueValue(
            fieldCode: 'LOCATION',
            valueIndex: null,
            optionValueCode: null,
            numericValue: null,
            unitCode: null,
            textValue: 'Front left wheel well',
          ),
        ],
    measurements: const [],
    evidence: const [],
    scoreOverrideReason: scoreOverrideReason,
  );
}

/// Shared base checklist fixture used by both widget tests and golden shots.
Checklist itemSheetChecklist({
  String status = 'IN_PROGRESS',
  Assessment? assessment,
  int minPhotos = 0,
}) {
  final base = fixtures.checklist(completed: 12);
  final j = base.job;
  final job = JobSummary(
    id: j.id,
    reference: j.reference,
    status: status,
    reviewStatus: j.reviewStatus,
    templateVersionId: j.templateVersionId,
    templateName: j.templateName,
    templateVersionNo: j.templateVersionNo,
    assignedTechnicianId: j.assignedTechnicianId,
    customerName: j.customerName,
    customerPhone: j.customerPhone,
    customerEmail: j.customerEmail,
    vehicleVin: j.vehicleVin,
    vehicleMake: j.vehicleMake,
    vehicleModel: j.vehicleModel,
    vehicleYear: j.vehicleYear,
    vehiclePlate: j.vehiclePlate,
    odometerValue: j.odometerValue,
    odometerUnit: j.odometerUnit,
    transmission: j.transmission,
    fuelType: j.fuelType,
    vehicleType: j.vehicleType,
    preferredLanguage: j.preferredLanguage,
    scheduledAt: j.scheduledAt,
    startedAt: j.startedAt,
    assessmentState: j.assessmentState,
    completedItems: 12,
    totalItems: base.items.length,
    version: j.version,
  );
  final items = [...base.items];
  final brakesIndex = items.indexWhere((i) => i.categoryCode == 'BRAKES');
  final idx = brakesIndex >= 0 ? brakesIndex : 0;
  final target = items[idx];
  items[idx] = ChecklistItem(
    itemCode: target.itemCode,
    itemVersionId: target.itemVersionId,
    categoryCode: 'BRAKES',
    sortOrder: 15,
    labelEn: 'Brake lines and hoses',
    labelAr: 'خراطيم وخطوط الفرامل',
    instructionEn: 'Inspect for cracking, leaks, or chafing along mounts.',
    instructionAr: 'افحص وجود تشققات أو تسربات أو احتكاك على الحوامل.',
    standardSpecEn: 'No leaks or cracks',
    standardSpecAr: 'لا يوجد تسرب أو تشققات',
    measurementUnit: 'mm',
    sensorTool: null,
    safetyCritical: true,
    multiPoint: false,
    multiPointIndexes: const [],
    allowFreeTextNote: false,
    noteRequirement: 'OPTIONAL',
    evidenceRules: [
      // Published DEFECT rule (enforced exactly, FIX.3/D-FF-03): the
      // seeded-style 2 photos / 1 video unless a caller overrides photos.
      EvidenceRule(
        resultCode: 'DEFECT_FOUND',
        minPhotos: minPhotos == 0 ? 2 : minPhotos,
        minVideos: 1,
        minNotesChars: 0,
        requiredEvidenceType: null,
      ),
    ],
    resultOptions: const [
      'NO_ISSUE_OBSERVED',
      'ATTENTION_RECOMMENDED',
      'DEFECT_FOUND',
      'NOT_APPLICABLE',
    ],
    issueFields: const [
      itemSheetSeverityField,
      IssueField(
        fieldCode: 'LOCATION',
        labelEn: 'Location',
        labelAr: 'الموقع',
        inputType: 'TEXT',
        optionSetCode: null,
        allowedOptionCodes: [],
        required: false,
        requiredForStatuses: [],
        minValue: null,
        maxValue: null,
        decimalPlaces: null,
        unitSetCode: null,
        dependsOnFieldCode: null,
        dependsOnValueCode: null,
        allowMultiple: false,
        allowFreeText: true,
        sortOrder: 2,
        options: [],
      ),
    ],
    measurementBands: const [
      MeasurementBand(
        fieldCode: 'MEASUREMENT',
        unitCode: 'mm',
        direction: 'LOWER_IS_WORSE',
        minValue: 0,
        maxValue: 3,
        resultCode: 'DEFECT_FOUND',
        defaultScore: 30,
        labelEn: 'Low',
        labelAr: 'منخفض',
      ),
    ],
    scoreBands: const [
      ScoreBand(
        resultCode: 'DEFECT_FOUND',
        minScore: 0,
        maxScore: 60,
        defaultScore: 30,
        criteriaEn: 'Defect',
        criteriaAr: 'عيب',
      ),
    ],
    assessment: assessment,
  );
  return Checklist(
    job: job,
    pinned: base.pinned,
    categories: base.categories,
    items: items,
    progress: ChecklistProgress(completed: 12, total: items.length),
    serverRevision: base.serverRevision,
  );
}
