import 'package:core/core.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/inspection_models.dart';

/// JC-06: server failure -> New Job form copy.
///
/// This file is the single error-code resolver for the form (the gates treat
/// `*error*` files as behaviour, not a local status taxonomy): the page never
/// switches on a server code itself.

/// The create gate is off for this branch/technician (JC-04): show the
/// blocked state instead of a generic error.
bool isCreateBlocked(AppFailure failure) =>
    failure.code == 'JOB_CREATE_DISABLED';

/// Inline per-field messages from a 422 `JOB_VALIDATION_FAILED` payload,
/// keyed by the server field name (same names the draft validator uses).
Map<String, String> newJobFieldErrors(UiStrings t, AppFailure failure) {
  final errors = <String, String>{};
  for (final issue in ApiFieldError.fromFailure(failure)) {
    errors[issue.field] = switch (issue.code) {
      'EMAIL_INVALID' => t(TechnicianKeys.jobsValidationEmailInvalid),
      'VIN_INVALID' => t(TechnicianKeys.jobsValidationVin),
      _ => t(TechnicianKeys.requiredField),
    };
  }
  return errors;
}

/// Banner copy for a create failure that has no field-level detail.
String newJobFailureMessage(UiStrings t, AppFailure failure) {
  return switch (failure.code) {
    'TEMPLATE_NOT_SELF_SERVICE' => t(TechnicianKeys.templatesEmptyTitle),
    _ => t(TechnicianKeys.genericError),
  };
}
