import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_draft.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_errors.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_fields.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_providers.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_sections.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_template_section.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// JC-06: technician New Job form (`/jobs/new`).
///
/// The technician creates a self-assigned job: organisation, branch and
/// assignee come from the session only (management-controlled assignment,
/// founder decision 2026-12-16), never from this form. Online the create goes
/// straight through [JobCreateService]; a transport failure queues it as a
/// local job (LOCAL badge in the bay) for replay by the sync engine.
class NewJobPage extends ConsumerStatefulWidget {
  const NewJobPage({super.key});

  @override
  ConsumerState<NewJobPage> createState() => _NewJobPageState();
}

class _NewJobPageState extends ConsumerState<NewJobPage> {
  final NewJobDraft _draft = NewJobDraft();
  final Map<String, String> _errors = <String, String>{};
  bool _submitting = false;
  bool _blocked = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _draft.preferredLanguage = ref.read(technicianBundledLocaleProvider);
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _clearError(String field) {
    if (!_errors.containsKey(field)) return;
    setState(() => _errors.remove(field));
  }

  void _back() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    GoRouter.maybeOf(context)?.go('/jobs');
  }

  Future<void> _submit() async {
    if (_submitting) return; // duplicate-submit guard
    final t = UiStrings.of(context);
    final errors = _draft.validate(t);
    if (errors.isNotEmpty) {
      setState(() {
        _errors
          ..clear()
          ..addAll(errors);
      });
      return;
    }
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final outcome = await ref
          .read(jobCreateServiceProvider)
          .createJob(_draft.toRequest());
      if (!mounted) return;
      ref
        ..invalidate(localJobsProvider)
        ..invalidate(syncQueueStatusProvider)
        ..invalidate(pendingOperationsProvider);
      final router = GoRouter.maybeOf(context);
      if (outcome.isQueued) {
        showAppSnackBar(context, message: t(TechnicianKeys.savedOnPhone));
        if (router != null) {
          router.go('/jobs');
        } else {
          Navigator.of(context).maybePop();
        }
        return;
      }
      final created = outcome.job!;
      showAppSnackBar(context, message: t(TechnicianKeys.jobsCreated));
      if (router != null) {
        router.pushReplacement('/jobs/${created.id}');
      } else {
        Navigator.of(context).maybePop();
      }
    } on AppFailure catch (failure) {
      if (!mounted) return;
      if (isCreateBlocked(failure)) {
        setState(() => _blocked = true);
      } else {
        final fieldErrors = newJobFieldErrors(t, failure);
        setState(() {
          if (fieldErrors.isEmpty) {
            _submitError = newJobFailureMessage(t, failure);
          } else {
            _errors.addAll(fieldErrors);
          }
        });
      }
    } on Object {
      if (mounted) {
        setState(() => _submitError = t(TechnicianKeys.genericError));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final initial = _draft.scheduledAt ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    setState(() {
      _draft.scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _errors.remove('scheduledAt');
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final templates = ref.watch(selfServiceTemplatesProvider);
    final online = ref.watch(connectivityProvider).value ?? true;
    final templateError = templates.error;
    final blocked =
        _blocked ||
        (templateError is AppFailure && isCreateBlocked(templateError));
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;

    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _header(t),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  hPad,
                  TorqueTokens.s16,
                  hPad,
                  TorqueTokens.s24,
                ),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!online) ...[
                          TorqueBanner(
                            key: const Key('new-job-offline-banner'),
                            message: t(TechnicianKeys.offlineBanner),
                            tone: TorqueBannerTone.signal,
                          ),
                          const SizedBox(height: TorqueTokens.s16),
                        ],
                        if (_submitError != null) ...[
                          TorqueBanner(
                            key: const Key('new-job-submit-error'),
                            message: _submitError!,
                            tone: TorqueBannerTone.danger,
                          ),
                          const SizedBox(height: TorqueTokens.s16),
                        ],
                        NewJobTemplateSection(
                          templates: templates,
                          selectedId: _draft.templateVersionId,
                          errorText: _errors['templateVersionId'],
                          onSelect: (template) => setState(() {
                            _draft.templateVersionId = template.versionId;
                            _errors.remove('templateVersionId');
                          }),
                          onRetry: () =>
                              ref.invalidate(selfServiceTemplatesProvider),
                        ),
                        const SizedBox(height: TorqueTokens.s16),
                        NewJobCustomerSection(
                          draft: _draft,
                          errors: _errors,
                          onFieldChanged: _clearError,
                        ),
                        const SizedBox(height: TorqueTokens.s16),
                        NewJobVehicleSection(
                          draft: _draft,
                          errors: _errors,
                          onFieldChanged: _clearError,
                          onChanged: () => setState(() {}),
                        ),
                        const SizedBox(height: TorqueTokens.s16),
                        NewJobScheduleSection(
                          scheduledAt: _draft.scheduledAt,
                          durationMinutes: _draft.durationMinutes,
                          errorText: _errors['scheduledAt'],
                          onStartNow: () => setState(() {
                            _draft.scheduledAt = null;
                            _errors.remove('scheduledAt');
                          }),
                          onPick: _pickSchedule,
                          onClear: () => setState(() {
                            _draft.scheduledAt = null;
                            _errors.remove('scheduledAt');
                          }),
                          onDuration: (minutes) =>
                              setState(() => _draft.durationMinutes = minutes),
                        ),
                        const SizedBox(height: TorqueTokens.s16),
                        NewJobConsentSection(
                          granted: _draft.consentGranted,
                          errorText: _errors['consentGranted'],
                          onChanged: (value) => setState(() {
                            _draft.consentGranted = value;
                            _errors.remove('consentGranted');
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _bottomBar(t, blocked: blocked),
          ],
        ),
      ),
    );
  }

  Widget _header(UiStrings t) {
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.canvas,
        border: Border(bottom: BorderSide(color: TorquePalette.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s16,
        TorqueTokens.s8,
        TorqueTokens.s16,
        TorqueTokens.s8,
      ),
      child: Row(
        children: [
          TorqueIconButton(
            key: const Key('new-job-back'),
            icon: Directionality.of(context) == TextDirection.rtl
                ? Icons.arrow_forward
                : Icons.arrow_back,
            tooltip: t(TechnicianKeys.commonBack),
            onPressed: _back,
          ),
          const SizedBox(width: TorqueTokens.s8),
          Expanded(
            child: Text(
              t(TechnicianKeys.jobsCreateTitle),
              style: context.torque.type.page,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(UiStrings t, {required bool blocked}) {
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(top: BorderSide(color: TorquePalette.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s16,
        TorqueTokens.s8,
        TorqueTokens.s16,
        TorqueTokens.s8,
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: TorqueButton(
              key: const Key('new-job-submit'),
              label: t(TechnicianKeys.jobsCreateCta),
              expand: true,
              loading: _submitting,
              onPressed: blocked || _submitting ? null : _submit,
            ),
          ),
        ),
      ),
    );
  }
}
