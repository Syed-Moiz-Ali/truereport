import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_draft.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_sections.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// JC-06: customer and vehicle cards of the New Job form. Split from the
/// page to respect the 400-line UI cap.

/// Customer identity fields (name and phone required, email optional).
class NewJobCustomerSection extends StatelessWidget {
  const NewJobCustomerSection({
    required this.draft,
    required this.errors,
    required this.onFieldChanged,
    super.key,
  });

  final NewJobDraft draft;
  final Map<String, String> errors;
  final ValueChanged<String> onFieldChanged;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return NewJobSectionCard(
      title: t(TechnicianKeys.jobsCreateStepCustomer),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TorqueField(
            key: const Key('new-job-customer-name'),
            label: '${t(TechnicianKeys.customerName)} *',
            controller: draft.customerName,
            errorText: errors['customerName'],
            textInputAction: TextInputAction.next,
            onChanged: (_) => onFieldChanged('customerName'),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueField(
            key: const Key('new-job-customer-phone'),
            label: '${t(TechnicianKeys.customerPhone)} *',
            hint: t(TechnicianKeys.contactPhone),
            controller: draft.customerPhone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            errorText: errors['customerPhone'],
            onChanged: (_) => onFieldChanged('customerPhone'),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueField(
            key: const Key('new-job-customer-email'),
            label: t(TechnicianKeys.customerEmail),
            helperText: t(TechnicianKeys.technicianOptional),
            controller: draft.customerEmail,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            errorText: errors['customerEmail'],
            onChanged: (_) => onFieldChanged('customerEmail'),
          ),
        ],
      ),
    );
  }
}

/// Vehicle identity fields plus the served option chips. The wire codes are
/// job-field enums, not reference taxonomy, so they stay local constants.
class NewJobVehicleSection extends StatelessWidget {
  const NewJobVehicleSection({
    required this.draft,
    required this.errors,
    required this.onFieldChanged,
    required this.onChanged,
    super.key,
  });

  final NewJobDraft draft;
  final Map<String, String> errors;
  final ValueChanged<String> onFieldChanged;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return NewJobSectionCard(
      title: t(TechnicianKeys.jobsCreateStepVehicle),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TorqueField(
            key: const Key('new-job-vehicle-make'),
            label: '${t(TechnicianKeys.vehicleMake)} *',
            controller: draft.vehicleMake,
            textInputAction: TextInputAction.next,
            errorText: errors['vehicleMake'],
            onChanged: (_) => onFieldChanged('vehicleMake'),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueField(
            key: const Key('new-job-vehicle-model'),
            label: '${t(TechnicianKeys.vehicleModel)} *',
            controller: draft.vehicleModel,
            textInputAction: TextInputAction.next,
            errorText: errors['vehicleModel'],
            onChanged: (_) => onFieldChanged('vehicleModel'),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueField(
            key: const Key('new-job-vehicle-year'),
            label: '${t(TechnicianKeys.vehicleYear)} *',
            controller: draft.vehicleYear,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            errorText: errors['vehicleYear'],
            onChanged: (_) => onFieldChanged('vehicleYear'),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueField(
            key: const Key('new-job-vehicle-vin'),
            label: '${t(TechnicianKeys.vehicleVin)} *',
            controller: draft.vehicleVin,
            textInputAction: TextInputAction.next,
            errorText: errors['vehicleVin'],
            onChanged: (_) => onFieldChanged('vehicleVin'),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueField(
            key: const Key('new-job-vehicle-plate'),
            label: '${t(TechnicianKeys.vehiclePlate)} *',
            controller: draft.vehiclePlate,
            textInputAction: TextInputAction.next,
            errorText: errors['vehiclePlate'],
            onChanged: (_) => onFieldChanged('vehiclePlate'),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueField(
            key: const Key('new-job-odometer'),
            label: '${t(TechnicianKeys.technicianEnterReading)} *',
            controller: draft.odometer,
            keyboardType: TextInputType.number,
            errorText: errors['odometerValue'],
            onChanged: (_) => onFieldChanged('odometerValue'),
          ),
          const SizedBox(height: TorqueTokens.s16),
          NewJobChoiceChips(
            label: t(TechnicianKeys.jobsFieldOdometerUnit),
            values: const ['KM', 'MI'],
            selected: draft.odometerUnit,
            keyPrefix: 'new-job-odometer-unit',
            onSelected: (value) {
              draft.odometerUnit = value;
              onChanged();
            },
          ),
          const SizedBox(height: TorqueTokens.s16),
          NewJobChoiceChips(
            label: t(TechnicianKeys.fuelPowertrainTypes),
            // gate-allow: codes - server wire enums for job fields; no
            // reference taxonomy serves them.
            values: const ['AUTOMATIC', 'MANUAL', 'CVT'],
            selected: draft.transmission,
            keyPrefix: 'new-job-transmission',
            onSelected: (value) {
              draft.transmission = value;
              onChanged();
            },
          ),
          const SizedBox(height: TorqueTokens.s8),
          NewJobChoiceChips(
            label: null,
            // gate-allow: codes - server wire enums for job fields; no
            // reference taxonomy serves them.
            values: const ['PETROL', 'DIESEL', 'HYBRID', 'ELECTRIC'],
            selected: draft.fuelType,
            keyPrefix: 'new-job-fuel',
            onSelected: (value) {
              draft.fuelType = value;
              onChanged();
            },
          ),
          const SizedBox(height: TorqueTokens.s16),
          NewJobChoiceChips(
            label: t(TechnicianKeys.jobsFieldPreferredLanguage),
            values: const ['EN', 'AR', 'ES', 'FR'],
            selected: draft.preferredLanguage.toUpperCase(),
            keyPrefix: 'new-job-language',
            onSelected: (value) {
              draft.preferredLanguage = value.toLowerCase();
              onChanged();
            },
          ),
        ],
      ),
    );
  }
}
