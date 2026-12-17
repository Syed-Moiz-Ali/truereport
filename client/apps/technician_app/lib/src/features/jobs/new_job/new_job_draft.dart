import 'package:flutter/widgets.dart';
import 'package:l10n/ui_strings.dart';

/// JC-06: New Job form values, inline validation and the server create body.
///
/// Kept out of the page so the page stays a layout/state shell. Field error
/// keys match the server `CreateJobRequest` field names, so a 422 field issue
/// lands on the same field the client validator would flag.
class NewJobDraft {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _vinPattern = RegExp(r'^[A-HJ-NPR-Z0-9]{17}$');

  final customerName = TextEditingController();
  final customerPhone = TextEditingController();
  final customerEmail = TextEditingController();
  final vehicleMake = TextEditingController();
  final vehicleModel = TextEditingController();
  final vehicleYear = TextEditingController();
  final vehicleVin = TextEditingController();
  final vehiclePlate = TextEditingController();
  final odometer = TextEditingController();

  String odometerUnit = 'KM';
  String transmission = 'AUTOMATIC';
  String fuelType = 'PETROL';
  String preferredLanguage = 'en';
  String? templateVersionId;
  bool consentGranted = false;
  DateTime? scheduledAt;
  int durationMinutes = 30;

  Iterable<TextEditingController> get _controllers => <TextEditingController>[
    customerName,
    customerPhone,
    customerEmail,
    vehicleMake,
    vehicleModel,
    vehicleYear,
    vehicleVin,
    vehiclePlate,
    odometer,
  ];

  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
  }

  /// Field name -> inline message; empty when the draft may be submitted.
  Map<String, String> validate(UiStrings t) {
    final errors = <String, String>{};
    if (templateVersionId == null) {
      errors['templateVersionId'] = t(TechnicianKeys.requiredField);
    }
    if (customerName.text.trim().isEmpty) {
      errors['customerName'] = t(TechnicianKeys.requiredField);
    }
    if (customerPhone.text.trim().isEmpty) {
      errors['customerPhone'] = t(TechnicianKeys.jobsValidationPhoneRequired);
    }
    final email = customerEmail.text.trim();
    if (email.isNotEmpty && !_emailPattern.hasMatch(email)) {
      errors['customerEmail'] = t(TechnicianKeys.jobsValidationEmailInvalid);
    }
    if (vehicleMake.text.trim().isEmpty) {
      errors['vehicleMake'] = t(TechnicianKeys.requiredField);
    }
    if (vehicleModel.text.trim().isEmpty) {
      errors['vehicleModel'] = t(TechnicianKeys.requiredField);
    }
    final year = int.tryParse(vehicleYear.text.trim());
    if (year == null || year < 1900 || year > 2100) {
      errors['vehicleYear'] = t(TechnicianKeys.requiredField);
    }
    final vin = vehicleVin.text.trim().toUpperCase();
    if (vin.isEmpty) {
      errors['vehicleVin'] = t(TechnicianKeys.requiredField);
    } else if (!_vinPattern.hasMatch(vin)) {
      errors['vehicleVin'] = t(TechnicianKeys.jobsValidationVin);
    }
    if (vehiclePlate.text.trim().isEmpty) {
      errors['vehiclePlate'] = t(TechnicianKeys.requiredField);
    }
    final distance = int.tryParse(odometer.text.trim());
    if (distance == null || distance < 0) {
      errors['odometerValue'] = t(TechnicianKeys.requiredField);
    }
    final scheduled = scheduledAt;
    if (scheduled != null && scheduled.isBefore(DateTime.now())) {
      errors['scheduledAt'] = t(TechnicianKeys.jobsScheduleRequired);
    }
    if (!consentGranted) {
      errors['consentGranted'] = t(TechnicianKeys.consentRequired);
    }
    return errors;
  }

  Map<String, dynamic> toRequest() => <String, dynamic>{
    'templateVersionId': templateVersionId,
    'customerName': customerName.text.trim(),
    'customerPhone': customerPhone.text.trim(),
    'customerEmail': _nullIfEmpty(customerEmail.text),
    'vehicleVin': vehicleVin.text.trim().toUpperCase(),
    'vehicleMake': vehicleMake.text.trim(),
    'vehicleModel': vehicleModel.text.trim(),
    'vehicleYear': int.tryParse(vehicleYear.text.trim()),
    'vehiclePlate': vehiclePlate.text.trim().toUpperCase(),
    'odometerValue': int.tryParse(odometer.text.trim()),
    'odometerUnit': odometerUnit,
    'transmission': transmission,
    'fuelType': fuelType,
    'preferredLanguage': preferredLanguage,
    'scheduledAt': scheduledAt?.toUtc().toIso8601String(),
    'durationMinutes': scheduledAt == null ? null : durationMinutes,
    'consentGranted': consentGranted,
  };

  static String? _nullIfEmpty(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
