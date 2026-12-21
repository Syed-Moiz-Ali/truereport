/// Typed validation reasons (T4): the UI maps each to copy and can
/// point at the offending section via fieldCode/valueIndex.
enum ItemValidationKind {
  resultRequired,
  measurementRequired,
  scoreRequired,
  scoreOutOfRange,
  scoreOverrideReasonRequired,
  evidenceRequired,
  issueFieldRequired,
  noteRequired,
  noteTooShort,
  reasonRequired,
  stageBlocked,
  readOnlyBlocked,
}

class ItemValidationIssue {
  const ItemValidationIssue(this.kind, {this.fieldCode, this.valueIndex});
  const ItemValidationIssue.readOnlyBlocked()
    : kind = ItemValidationKind.readOnlyBlocked,
      fieldCode = null,
      valueIndex = null;
  const ItemValidationIssue.resultRequired()
    : kind = ItemValidationKind.resultRequired,
      fieldCode = null,
      valueIndex = null;

  final ItemValidationKind kind;
  final String? fieldCode;
  final String? valueIndex;

  @override
  bool operator ==(Object other) =>
      other is ItemValidationIssue &&
      other.kind == kind &&
      other.fieldCode == fieldCode &&
      other.valueIndex == valueIndex;

  @override
  int get hashCode => Object.hash(kind, fieldCode, valueIndex);
}

/// Outcome of [ItemAssessmentController.save].
sealed class ItemSaveOutcome {
  const ItemSaveOutcome();
}

class ItemSaveSuccess extends ItemSaveOutcome {
  const ItemSaveSuccess({required this.offline});
  final bool offline;
}

class ItemSaveValidationFailed extends ItemSaveOutcome {
  const ItemSaveValidationFailed(this.issues);
  final List<ItemValidationIssue> issues;
}

class ItemSaveFailure extends ItemSaveOutcome {
  const ItemSaveFailure({this.alreadyBusy = false});
  final bool alreadyBusy;
}
