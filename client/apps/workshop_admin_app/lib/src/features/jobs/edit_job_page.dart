import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';

import '../../admin_providers.dart';
import '../../workshop_job_models.dart';
import '../../workshop_job_providers.dart';
import 'shared/job_error_copy.dart';
import 'wizard/wizard_form_state.dart';
import 'wizard/wizard_customer_step.dart';
import 'wizard/wizard_vehicle_step.dart';

class EditJobPage extends ConsumerStatefulWidget {
  const EditJobPage({required this.job, super.key});
  final CleanJob job;
  @override
  ConsumerState<EditJobPage> createState() => _EditJobPageState();
}

class _EditJobPageState extends ConsumerState<EditJobPage> {
  final _form = WizardFormState();
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final job = widget.job;
    _form.customerName.text = job.customerName;
    _form.customerPhone.text = job.customerPhone ?? '';
    _form.customerEmail.text = job.customerEmail ?? '';
    _form.vehicleMake.text = job.vehicleMake;
    _form.vehicleModel.text = job.vehicleModel;
    _form.vehicleVin.text = job.vehicleVin ?? '';
    _form.vehicleYear.text = job.vehicleYear?.toString() ?? '';
    _form.vehiclePlate.text = job.vehiclePlate ?? '';
    _form.odometer.text = job.odometerValue?.toString() ?? '';
    _form.odometerUnit = job.odometerUnit ?? 'KM';
    _form.transmission = job.transmission ?? 'AUTOMATIC';
    _form.fuelType = job.fuelType ?? 'PETROL';
    _form.preferredLanguage = job.preferredLanguage ?? 'en';
    _form.templateVersionId = job.templateVersionId;
  }

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = UiStrings.of(context);
    final validation = _form.validateStep(0, t) ?? _form.validateStep(1, t);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    if (widget.job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final request = _form.toRequest();
      await ref
          .read(adminApiProvider)
          .updateCleanJob(
            widget.job.id,
            UpdateCleanJob(
              customerName: request.customerName,
              customerPhone: request.customerPhone,
              customerEmail: request.customerEmail,
              vehicleVin: request.vehicleVin,
              vehicleMake: request.vehicleMake,
              vehicleModel: request.vehicleModel,
              vehicleYear: request.vehicleYear,
              vehiclePlate: request.vehiclePlate,
              odometerValue: request.odometerValue,
              odometerUnit: request.odometerUnit,
              transmission: request.transmission,
              fuelType: request.fuelType,
              preferredLanguage: request.preferredLanguage,
              version: widget.job.version,
            ),
          );
      if (!mounted) return;
      ref.invalidate(cleanJobProvider(widget.job.id));
      ref.invalidate(cleanJobsProvider);
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (mounted) setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t(WorkshopAdminKeys.jobsEdit))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WizardCustomerStep(
                  name: _form.customerName,
                  phone: _form.customerPhone,
                  email: _form.customerEmail,
                ),
                const SizedBox(height: 24),
                WizardVehicleStep(
                  make: _form.vehicleMake,
                  model: _form.vehicleModel,
                  year: _form.vehicleYear,
                  vin: _form.vehicleVin,
                  plate: _form.vehiclePlate,
                  odometer: _form.odometer,
                  odometerUnit: _form.odometerUnit,
                  transmission: _form.transmission,
                  fuelType: _form.fuelType,
                  onOdometerUnit: (v) => setState(() => _form.odometerUnit = v),
                  onTransmission: (v) => setState(() => _form.transmission = v),
                  onFuelType: (v) => setState(() => _form.fuelType = v),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(t(WorkshopAdminKeys.save)),
                ),
                if (_busy) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
