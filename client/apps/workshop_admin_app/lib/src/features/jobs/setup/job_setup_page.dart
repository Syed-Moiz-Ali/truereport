import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/assign/assign_sheet.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_error_copy.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reschedule_sheet.dart';
import 'package:workshop_admin_app/src/features/jobs/wizard/wizard_form_state.dart';
import 'package:workshop_admin_app/src/features/reports/report_language_options.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Unified Job setup workspace ("The Bench") for creating (`/workshop/jobs/new`)
/// and editing (`/workshop/jobs/:id/edit`) a job inside [WorkshopAdminShell].
class JobSetupPage extends ConsumerStatefulWidget {
  const JobSetupPage({this.jobId, this.now, super.key});

  final String? jobId;
  final DateTime Function()? now;

  bool get isEdit => jobId != null && jobId!.trim().isNotEmpty;

  @override
  ConsumerState<JobSetupPage> createState() => _JobSetupPageState();
}

class _JobSetupPageState extends ConsumerState<JobSetupPage> {
  final _form = WizardFormState();

  final _nameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _makeFocus = FocusNode();
  final _modelFocus = FocusNode();
  final _yearFocus = FocusNode();
  final _vinFocus = FocusNode();
  final _plateFocus = FocusNode();
  final _odometerFocus = FocusNode();
  final _durationFocus = FocusNode();

  bool _busy = false;
  bool _conflict = false;
  String? _error;
  String? _seededJobId;
  bool _summaryExpanded = false;
  final Map<String, String> _fieldErrors = <String, String>{};

  @override
  void initState() {
    super.initState();
    if (!widget.isEdit) {
      final active = ref.read(workshopBundledLocaleProvider);
      if (active.isNotEmpty) {
        _form.preferredLanguage = active;
      }
    }
    for (final c in <TextEditingController>[
      _form.customerName,
      _form.customerPhone,
      _form.customerEmail,
      _form.vehicleMake,
      _form.vehicleModel,
      _form.vehicleYear,
      _form.vehicleVin,
      _form.vehiclePlate,
      _form.odometer,
      _form.durationMinutes,
    ]) {
      c.addListener(_onFormChanged);
    }
  }

  void _onFormChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _form.dispose();
    for (final node in <FocusNode>[
      _nameFocus,
      _phoneFocus,
      _emailFocus,
      _makeFocus,
      _modelFocus,
      _yearFocus,
      _vinFocus,
      _plateFocus,
      _odometerFocus,
      _durationFocus,
    ]) {
      node.dispose();
    }
    super.dispose();
  }

  void _seedFromJob(CleanJob job) {
    if (_seededJobId == job.id) return;
    _seededJobId = job.id;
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
    _form.technicianId = job.assignedTechnicianId;
  }

  void _back() {
    final router = GoRouter.maybeOf(context);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (router != null) {
      if (widget.isEdit) {
        router.go('/workshop/jobs/${widget.jobId}');
      } else {
        router.go('/workshop/jobs');
      }
    }
  }

  void _reload() {
    if (!widget.isEdit) return;
    setState(() {
      _error = null;
      _conflict = false;
      _seededJobId = null;
    });
    ref.invalidate(cleanJobProvider(widget.jobId!));
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: WsPalette.ink,
      ),
    );
  }

  String? _validateAndFocus(UiStrings t) {
    _fieldErrors.clear();
    FocusNode? targetFocus;
    String? firstMessage;

    void fail(String key, String message, [FocusNode? node]) {
      _fieldErrors[key] = message;
      firstMessage ??= message;
      targetFocus ??= node;
    }

    final step0 = _form.validateStep(0, t);
    if (step0 != null) {
      if (_form.customerName.text.trim().isEmpty) {
        fail('name', step0, _nameFocus);
      } else if (_form.customerPhone.text.trim().isEmpty) {
        fail('phone', step0, _phoneFocus);
      } else {
        fail('email', step0, _emailFocus);
      }
    }

    final step1 = _form.validateStep(1, t);
    if (step1 != null) {
      final vin = _form.vehicleVin.text.trim();
      final yearText = _form.vehicleYear.text.trim();
      final distText = _form.odometer.text.trim();
      final year = yearText.isEmpty ? null : int.tryParse(yearText);
      final dist = distText.isEmpty ? null : int.tryParse(distText);
      if (_form.vehicleMake.text.trim().isEmpty) {
        fail('make', step1, _makeFocus);
      } else if (_form.vehicleModel.text.trim().isEmpty) {
        fail('model', step1, _modelFocus);
      } else if (_form.vehiclePlate.text.trim().isEmpty) {
        fail('plate', step1, _plateFocus);
      } else if (vin.isNotEmpty &&
          !RegExp(r'^[A-HJ-NPR-Z0-9]{17}$').hasMatch(vin.toUpperCase())) {
        fail('vin', step1, _vinFocus);
      } else if (yearText.isNotEmpty &&
          (year == null || year < 1900 || year > 2100)) {
        fail('year', step1, _yearFocus);
      } else if (distText.isNotEmpty && (dist == null || dist < 0)) {
        fail('odometer', step1, _odometerFocus);
      }
    }

    if (!widget.isEdit) {
      final step2 = _form.validateStep(2, t);
      if (step2 != null) {
        fail('template', step2);
      }
      final step3 = _form.validateStep(3, t);
      if (step3 != null) {
        fail('duration', step3, _durationFocus);
      }
    }

    if (firstMessage != null) {
      setState(() {
        _error = firstMessage;
        _conflict = false;
      });
      if (targetFocus != null) {
        targetFocus!.requestFocus();
        final ctx = targetFocus!.context;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 200),
            alignment: 0.25,
          );
        }
      }
    }
    return firstMessage;
  }

  Future<void> _submitCreate() async {
    if (_busy) return;
    final t = UiStrings.of(context);
    if (_validateAndFocus(t) != null) return;

    setState(() {
      _busy = true;
      _error = null;
      _conflict = false;
    });
    try {
      final created = await ref
          .read(adminApiProvider)
          .createCleanJob(_form.toRequest());
      if (!mounted) return;
      ref.invalidate(cleanJobsProvider);
      ref.invalidate(cleanJobCountsProvider);
      _toast(t(WorkshopAdminKeys.jobsCreated));
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/workshop/jobs/${created.id}');
      } else {
        Navigator.of(context).pop(created);
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = jobErrorCopy(t, error);
        _conflict = error is AppFailure && error.statusCode == 409;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitEdit(CleanJob job) async {
    if (_busy) return;
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    if (_validateAndFocus(t) != null) return;

    setState(() {
      _busy = true;
      _error = null;
      _conflict = false;
    });
    try {
      final request = _form.toRequest();
      await ref
          .read(adminApiProvider)
          .updateCleanJob(
            job.id,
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
              version: job.version,
            ),
          );
      if (!mounted) return;
      ref.invalidate(cleanJobProvider(job.id));
      ref.invalidate(cleanJobsProvider);
      _toast(t(WorkshopAdminKeys.save));
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/workshop/jobs/${job.id}');
      } else {
        Navigator.of(context).pop();
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = jobErrorCopy(t, error);
        _conflict = error is AppFailure && error.statusCode == 409;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openTemplateSheet(List<AvailableTemplate> items) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TemplatePickerSheet(
        templates: items,
        selectedId: _form.templateVersionId,
      ),
    );
    if (chosen != null && mounted) {
      setState(() {
        _form.templateVersionId = chosen;
        _fieldErrors.remove('template');
      });
    }
  }

  Future<void> _openScheduleSheet() async {
    final result =
        await showModalBottomSheet<({DateTime? scheduledAt, bool clear})>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => _SchedulePickerSheet(
            initial: _form.scheduledAt,
            durationController: _form.durationMinutes,
            now: widget.now,
          ),
        );
    if (result == null || !mounted) return;
    setState(() {
      if (result.clear || result.scheduledAt == null) {
        _form.startImmediately();
      } else {
        _form.scheduleAt(result.scheduledAt!);
      }
    });
  }

  Future<void> _openEditAssign(CleanJob job) async {
    final changed = await showAssignSheet(context, job: job);
    if (changed == true && mounted) {
      ref.invalidate(cleanJobProvider(job.id));
      ref.invalidate(cleanJobsProvider);
    }
  }

  Future<void> _openEditReschedule(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      _toast(t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    final result = await showRescheduleSheet(context, job);
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(adminApiProvider)
          .rescheduleCleanJob(
            job.id,
            result.start.toUtc().toIso8601String(),
            result.reason,
            job.version!,
            result.duration,
          );
      if (!mounted) return;
      ref.invalidate(cleanJobProvider(job.id));
      ref.invalidate(cleanJobsProvider);
      _toast(t(WorkshopAdminKeys.jobsReschedule));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = jobErrorCopy(t, error);
        _conflict = error is AppFailure && error.statusCode == 409;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final wide = MediaQuery.sizeOf(context).width >= WsBreakpoints.tablet;
    final jobStatuses =
        ref.watch(statusesProvider('job')).value ?? const <ReferenceRecord>[];

    if (!widget.isEdit) {
      return _buildShell(
        context,
        t: t,
        wide: wide,
        job: null,
        jobStatuses: jobStatuses,
      );
    }

    final jobAsync = ref.watch(cleanJobProvider(widget.jobId!));
    return jobAsync.when(
      loading: () => _SetupSkeleton(
        onBack: _back,
        title: t(WorkshopAdminKeys.jobsSetupEditTitle),
      ),
      error: (error, _) {
        final notFound = error is AppFailure && error.statusCode == 404;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: context.gutter.add(
                const EdgeInsetsDirectional.symmetric(vertical: 24),
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SetupHeader(
                      title: t(WorkshopAdminKeys.jobsSetupEditTitle),
                      reference: '',
                      statusInfo: null,
                      onBack: _back,
                    ),
                    const SizedBox(height: 16),
                    if (notFound)
                      WsEmpty(
                        key: const Key('setup-not-found-empty'),
                        title: t(WorkshopAdminKeys.jobsNotFound),
                        action: WsButton(
                          label: t(WorkshopAdminKeys.commonBack),
                          variant: WsButtonVariant.tonal,
                          onPressed: _back,
                        ),
                      )
                    else
                      WsError(
                        key: const Key('setup-load-error'),
                        message: jobErrorCopy(t, error),
                        retryLabel: t(WorkshopAdminKeys.retryAction),
                        onRetry: _reload,
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
      data: (job) {
        _seedFromJob(job);
        return _buildShell(
          context,
          t: t,
          wide: wide,
          job: job,
          jobStatuses: jobStatuses,
        );
      },
    );
  }

  Widget _buildShell(
    BuildContext context, {
    required UiStrings t,
    required bool wide,
    required CleanJob? job,
    required List<ReferenceRecord> jobStatuses,
  }) {
    final missingVersion = widget.isEdit && job?.version == null;
    final primaryLabel = widget.isEdit
        ? t(WorkshopAdminKeys.jobsSetupSave)
        : t(WorkshopAdminKeys.jobsSetupCreate);
    final VoidCallback? primaryAction = (_busy || missingVersion)
        ? null
        : (widget.isEdit ? () => _submitEdit(job!) : _submitCreate);

    final statusInfo = job == null || job.status.isEmpty
        ? null
        : _resolveStatus(t, jobStatuses, job.status);

    final templatesAsync = ref.watch(availableTemplatesProvider);
    final staffAsync = ref.watch(staffProvider);
    final languagesAsync = ref.watch(workshopLanguagesProvider);
    final selectedTemplate = _findTemplate(
      templatesAsync.asData?.value,
      _form.templateVersionId,
    );
    final selectedTech = _findTech(
      staffAsync.asData?.value,
      _form.technicianId,
    );

    final summaryCard = _SummaryCard(
      isEdit: widget.isEdit,
      form: _form,
      job: job,
      selectedTemplate: selectedTemplate,
      selectedTech: selectedTech,
      languages: languagesAsync.asData?.value,
      primaryLabel: primaryLabel,
      busy: _busy,
      onSubmit: primaryAction,
      showPrimaryInCard: wide,
      collapsed: !wide && !_summaryExpanded,
      onToggleCollapsed: () =>
          setState(() => _summaryExpanded = !_summaryExpanded),
    );

    final formColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _CustomerCard(
          form: _form,
          nameFocus: _nameFocus,
          phoneFocus: _phoneFocus,
          emailFocus: _emailFocus,
          fieldErrors: _fieldErrors,
        ),
        const SizedBox(height: 16),
        _VehicleCard(
          form: _form,
          makeFocus: _makeFocus,
          modelFocus: _modelFocus,
          yearFocus: _yearFocus,
          vinFocus: _vinFocus,
          plateFocus: _plateFocus,
          odometerFocus: _odometerFocus,
          fieldErrors: _fieldErrors,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 16),
        _InspectionCard(
          isEdit: widget.isEdit,
          job: job,
          templatesAsync: templatesAsync,
          selectedId: _form.templateVersionId,
          errorText: _fieldErrors['template'],
          onSelect: (id) => setState(() {
            _form.templateVersionId = id;
            _fieldErrors.remove('template');
          }),
          onOpenSheet: _openTemplateSheet,
          onRetry: () => ref.invalidate(availableTemplatesProvider),
        ),
        const SizedBox(height: 16),
        _AssignmentCard(
          isEdit: widget.isEdit,
          job: job,
          form: _form,
          durationFocus: _durationFocus,
          durationError: _fieldErrors['duration'],
          staffAsync: staffAsync,
          languages: languagesAsync.asData?.value,
          onTechChanged: (id) => setState(() => _form.technicianId = id),
          onStartNow: () => setState(_form.startImmediately),
          onOpenSchedule: _openScheduleSheet,
          onLanguageChanged: (lang) =>
              setState(() => _form.preferredLanguage = lang),
          onConsentChanged: (v) => setState(() => _form.consentGranted = v),
          onEditAssign: job == null ? null : () => _openEditAssign(job),
          onEditReschedule: job == null ? null : () => _openEditReschedule(job),
        ),
        const SizedBox(height: 16),
        _ReviewCard(
          isEdit: widget.isEdit,
          form: _form,
          job: job,
          selectedTemplate: selectedTemplate,
          selectedTech: selectedTech,
          languages: languagesAsync.asData?.value,
        ),
        if (!wide) ...[const SizedBox(height: 16), summaryCard],
      ],
    );

    final scrollBody = CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.gutter.add(
            const EdgeInsetsDirectional.symmetric(vertical: 24),
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _SetupHeader(
                  title: widget.isEdit
                      ? t(WorkshopAdminKeys.jobsSetupEditTitle)
                      : t(WorkshopAdminKeys.jobsSetupTitle),
                  reference: job?.reference ?? '',
                  statusInfo: statusInfo,
                  onBack: _back,
                ),
                if (missingVersion) ...[
                  const SizedBox(height: 16),
                  WsBanner(
                    key: const Key('setup-no-version-banner'),
                    message: t(WorkshopAdminKeys.jobsNoVersion),
                    tone: WsTone.warning,
                    actionLabel: t(WorkshopAdminKeys.retryAction),
                    onAction: _reload,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  WsBanner(
                    key: const Key('setup-error-banner'),
                    message: _error!,
                    tone: WsTone.danger,
                    actionLabel: _conflict
                        ? t(WorkshopAdminKeys.retryAction)
                        : null,
                    onAction: _conflict ? _reload : null,
                  ),
                ],
                const SizedBox(height: 20),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 8, child: formColumn),
                      const SizedBox(width: 20),
                      Expanded(flex: 4, child: summaryCard),
                    ],
                  )
                else
                  formColumn,
              ],
            ),
          ),
        ),
      ],
    );

    if (wide) {
      return scrollBody;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: scrollBody),
        Container(
          key: const Key('setup-phone-bar'),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 10,
          ),
          decoration: const BoxDecoration(
            color: WsPalette.card,
            border: Border(top: BorderSide(color: WsPalette.border)),
            boxShadow: WsPalette.lift1,
          ),
          child: SizedBox(
            height: 52,
            child: WsButton(
              key: const Key('setup-submit-button'),
              label: primaryLabel,
              variant: WsButtonVariant.primary,
              loading: _busy,
              expand: true,
              onPressed: primaryAction,
            ),
          ),
        ),
      ],
    );
  }
}

class _SetupHeader extends StatelessWidget {
  const _SetupHeader({
    required this.title,
    required this.reference,
    required this.statusInfo,
    required this.onBack,
  });

  final String title;
  final String reference;
  final ({String label, WsTone tone})? statusInfo;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WsIconButton(
          key: const Key('setup-back'),
          icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
          semanticLabel: t(WorkshopAdminKeys.commonBack),
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reference.isNotEmpty || statusInfo != null) ...[
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (reference.isNotEmpty)
                      WsLtrText(
                        reference,
                        maxLines: 1,
                        overflow: TextOverflow.visible,
                        style: type.meta.copyWith(
                          color: WsPalette.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (statusInfo != null)
                      WsPill(label: statusInfo!.label, tone: statusInfo!.tone),
                  ],
                ),
                const SizedBox(height: 4),
              ],
              Text(title, style: type.page.copyWith(color: WsPalette.ink)),
            ],
          ),
        ),
      ],
    );
  }
}

class _TwoColGrid extends StatelessWidget {
  const _TwoColGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCol = constraints.maxWidth >= WsBreakpoints.phone;
        if (!twoCol) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 14),
                children[i],
              ],
            ],
          );
        }
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += 2) {
          if (i > 0) rows.add(const SizedBox(height: 14));
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: children[i]),
                const SizedBox(width: 14),
                Expanded(
                  child: i + 1 < children.length
                      ? children[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: rows,
        );
      },
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.form,
    required this.nameFocus,
    required this.phoneFocus,
    required this.emailFocus,
    required this.fieldErrors,
  });

  final WizardFormState form;
  final FocusNode nameFocus;
  final FocusNode phoneFocus;
  final FocusNode emailFocus;
  final Map<String, String> fieldErrors;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return WsSurface(
      key: const Key('setup-customer-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsSetupCustomer)),
      child: _TwoColGrid(
        children: [
          WsField(
            key: const Key('setup-customer-name'),
            label: '${t(WorkshopAdminKeys.customerName)} *',
            hintText: t(WorkshopAdminKeys.fullNameHint),
            controller: form.customerName,
            focusNode: nameFocus,
            errorText: fieldErrors['name'],
            onChanged: (_) => fieldErrors.remove('name'),
          ),
          WsField(
            key: const Key('setup-customer-phone'),
            label: '${t(WorkshopAdminKeys.customerPhone)} *',
            hintText: t(WorkshopAdminKeys.contactPhone),
            controller: form.customerPhone,
            focusNode: phoneFocus,
            errorText: fieldErrors['phone'],
            onChanged: (_) => fieldErrors.remove('phone'),
          ),
          WsField(
            key: const Key('setup-customer-email'),
            label: t(WorkshopAdminKeys.customerEmail),
            hintText: t(WorkshopAdminKeys.email),
            controller: form.customerEmail,
            focusNode: emailFocus,
            errorText: fieldErrors['email'],
            onChanged: (_) => fieldErrors.remove('email'),
          ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.form,
    required this.makeFocus,
    required this.modelFocus,
    required this.yearFocus,
    required this.vinFocus,
    required this.plateFocus,
    required this.odometerFocus,
    required this.fieldErrors,
    required this.onChanged,
  });

  final WizardFormState form;
  final FocusNode makeFocus;
  final FocusNode modelFocus;
  final FocusNode yearFocus;
  final FocusNode vinFocus;
  final FocusNode plateFocus;
  final FocusNode odometerFocus;
  final Map<String, String> fieldErrors;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return WsSurface(
      key: const Key('setup-vehicle-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsSetupVehicle)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _TwoColGrid(
            children: [
              WsField(
                key: const Key('setup-vehicle-make'),
                label: '${t(WorkshopAdminKeys.vehicleMake)} *',
                controller: form.vehicleMake,
                focusNode: makeFocus,
                errorText: fieldErrors['make'],
                onChanged: (_) => fieldErrors.remove('make'),
              ),
              WsField(
                key: const Key('setup-vehicle-model'),
                label: '${t(WorkshopAdminKeys.vehicleModel)} *',
                controller: form.vehicleModel,
                focusNode: modelFocus,
                errorText: fieldErrors['model'],
                onChanged: (_) => fieldErrors.remove('model'),
              ),
              WsField(
                key: const Key('setup-vehicle-year'),
                label: t(WorkshopAdminKeys.vehicleYear),
                controller: form.vehicleYear,
                focusNode: yearFocus,
                errorText: fieldErrors['year'],
                onChanged: (_) => fieldErrors.remove('year'),
              ),
              WsField(
                key: const Key('setup-vehicle-plate'),
                label: '${t(WorkshopAdminKeys.vehiclePlate)} *',
                controller: form.vehiclePlate,
                focusNode: plateFocus,
                errorText: fieldErrors['plate'],
                onChanged: (_) => fieldErrors.remove('plate'),
              ),
              WsField(
                key: const Key('setup-vehicle-vin'),
                label: t(WorkshopAdminKeys.vehicleVin),
                helperText: t(WorkshopAdminKeys.jobsSetupVinHelper),
                controller: form.vehicleVin,
                focusNode: vinFocus,
                errorText: fieldErrors['vin'],
                onChanged: (_) => fieldErrors.remove('vin'),
              ),
              WsField(
                key: const Key('setup-vehicle-odometer'),
                label: t(WorkshopAdminKeys.jobsFieldOdometer),
                controller: form.odometer,
                focusNode: odometerFocus,
                errorText: fieldErrors['odometer'],
                onChanged: (_) => fieldErrors.remove('odometer'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ChoiceRow(
            label: t(WorkshopAdminKeys.jobsFieldOdometerUnit),
            values: const ['KM', 'MI'],
            selected: form.odometerUnit,
            keyPrefix: 'setup-odometer-unit',
            onSelected: (v) {
              form.odometerUnit = v;
              onChanged();
            },
          ),
          const SizedBox(height: 14),
          _ChoiceRow(
            label: t(WorkshopAdminKeys.jobsFieldTransmission),
            values: const ['AUTOMATIC', 'MANUAL', 'CVT'],
            selected: form.transmission,
            keyPrefix: 'setup-transmission',
            onSelected: (v) {
              form.transmission = v;
              onChanged();
            },
          ),
          const SizedBox(height: 14),
          _ChoiceRow(
            label: t(WorkshopAdminKeys.jobsFieldFuelType),
            values: const ['PETROL', 'DIESEL', 'HYBRID', 'ELECTRIC'],
            selected: form.fuelType,
            keyPrefix: 'setup-fuel',
            onSelected: (v) {
              form.fuelType = v;
              onChanged();
            },
          ),
        ],
      ),
    );
  }
}

class _InspectionCard extends StatelessWidget {
  const _InspectionCard({
    required this.isEdit,
    required this.job,
    required this.templatesAsync,
    required this.selectedId,
    required this.errorText,
    required this.onSelect,
    required this.onOpenSheet,
    required this.onRetry,
  });

  final bool isEdit;
  final CleanJob? job;
  final AsyncValue<List<AvailableTemplate>> templatesAsync;
  final String? selectedId;
  final String? errorText;
  final ValueChanged<String> onSelect;
  final ValueChanged<List<AvailableTemplate>> onOpenSheet;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    if (isEdit && job != null) {
      return WsSurface(
        key: const Key('setup-inspection-card'),
        header: WsSectionHeader(
          title: t(WorkshopAdminKeys.jobsSetupInspection),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: WsPalette.sunken,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: WsPalette.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      job!.templateName,
                      style: type.body.copyWith(
                        color: WsPalette.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (job!.templateVersionNo != null) ...[
                      const SizedBox(height: 2),
                      WsLtrText(
                        'v${job!.templateVersionNo}',
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                    ],
                  ],
                ),
              ),
              WsPill(
                label: t(WorkshopAdminKeys.commonYes),
                tone: WsTone.neutral,
              ),
            ],
          ),
        ),
      );
    }

    final isPhone = context.isPhone;

    return WsSurface(
      key: const Key('setup-inspection-card'),
      header: WsSectionHeader(
        title: '${t(WorkshopAdminKeys.jobsSetupInspection)} *',
      ),
      child: templatesAsync.when(
        loading: () => const WsSkeleton(lines: 3, card: false),
        error: (error, _) => WsError(
          message: jobErrorCopy(t, error),
          retryLabel: t(WorkshopAdminKeys.retryAction),
          onRetry: onRetry,
        ),
        data: (items) {
          if (items.isEmpty) {
            return WsEmpty(title: t(WorkshopAdminKeys.jobsTemplatesEmpty));
          }
          final selected = _findTemplate(items, selectedId);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (errorText != null) ...[
                WsBanner(message: errorText!, tone: WsTone.danger),
                const SizedBox(height: 12),
              ],
              if (isPhone)
                WsButton(
                  key: const Key('setup-template-picker-button'),
                  label: selected == null
                      ? t(WorkshopAdminKeys.jobsTemplatesAvailable)
                      : '${selected.name} · v${selected.versionNo}',
                  variant: WsButtonVariant.tonal,
                  expand: true,
                  onPressed: () => onOpenSheet(items),
                )
              else
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _TemplateOptionTile(
                    key: Key('setup-template-${items[i].versionId}'),
                    template: items[i],
                    selected: items[i].versionId == selectedId,
                    onTap: () => onSelect(items[i].versionId),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _TemplateOptionTile extends StatelessWidget {
  const _TemplateOptionTile({
    required this.template,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final AvailableTemplate template;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? WsPalette.accentSoft : WsPalette.sunken,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? WsPalette.accent : WsPalette.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      template.name,
                      style: type.body.copyWith(
                        color: WsPalette.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        WsLtrText(
                          'v${template.versionNo}',
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                        Text(
                          t(WorkshopAdminKeys.technicianItemsCount, {
                            'count': template.itemCount,
                          }),
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                color: selected ? WsPalette.accent : WsPalette.muted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssignmentCard extends ConsumerWidget {
  const _AssignmentCard({
    required this.isEdit,
    required this.job,
    required this.form,
    required this.durationFocus,
    required this.durationError,
    required this.staffAsync,
    required this.languages,
    required this.onTechChanged,
    required this.onStartNow,
    required this.onOpenSchedule,
    required this.onLanguageChanged,
    required this.onConsentChanged,
    required this.onEditAssign,
    required this.onEditReschedule,
  });

  final bool isEdit;
  final CleanJob? job;
  final WizardFormState form;
  final FocusNode durationFocus;
  final String? durationError;
  final AsyncValue<List<StaffMember>> staffAsync;
  final List<WorkshopLanguage>? languages;
  final ValueChanged<String?> onTechChanged;
  final VoidCallback onStartNow;
  final VoidCallback onOpenSchedule;
  final ValueChanged<String> onLanguageChanged;
  final ValueChanged<bool> onConsentChanged;
  final VoidCallback? onEditAssign;
  final VoidCallback? onEditReschedule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    final langSection = _LanguageChoiceRow(
      selected: form.preferredLanguage,
      languages: languages,
      onChanged: onLanguageChanged,
    );

    if (isEdit && job != null) {
      final techName = (job!.assignedTechnicianName ?? '').trim();
      final scheduledText = (job!.scheduledAt ?? '').trim().isEmpty
          ? t(WorkshopAdminKeys.jobsSetupStartNow)
          : WorkshopClock.formatInstantWithZone(context, job!.scheduledAt!);

      return WsSurface(
        key: const Key('setup-assignment-card'),
        header: WsSectionHeader(
          title: t(WorkshopAdminKeys.jobsSetupAssignment),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            langSection,
            const SizedBox(height: 16),
            const Divider(height: 1, color: WsPalette.border),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t(WorkshopAdminKeys.jobsTechnician),
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        techName.isEmpty
                            ? t(WorkshopAdminKeys.jobsAssignLater)
                            : techName,
                        style: type.body.copyWith(
                          color: WsPalette.ink,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                WsButton(
                  key: const Key('setup-edit-assign'),
                  label: t(WorkshopAdminKeys.assign),
                  variant: WsButtonVariant.tonal,
                  onPressed: onEditAssign,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t(WorkshopAdminKeys.jobsSetupScheduled),
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        scheduledText,
                        style: type.body.copyWith(
                          color: WsPalette.ink,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                WsButton(
                  key: const Key('setup-edit-reschedule'),
                  label: t(WorkshopAdminKeys.jobsReschedule),
                  variant: WsButtonVariant.tonal,
                  onPressed: onEditReschedule,
                ),
              ],
            ),
          ],
        ),
      );
    }

    final consentStatuses = ref.watch(statusesProvider('consent')).value;
    final consentCaption = referenceStatusText(
      consentStatuses,
      consentStatusCode(form.consentGranted),
      strings: t,
    );

    return WsSurface(
      key: const Key('setup-assignment-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsSetupAssignment)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t(WorkshopAdminKeys.jobsSelectTechnician),
            style: type.meta.copyWith(color: WsPalette.ink),
          ),
          const SizedBox(height: 8),
          staffAsync.when(
            loading: () => const WsSkeleton(lines: 2, card: false),
            error: (_, _) => Text(
              t(WorkshopAdminKeys.commonLoadFailed),
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
            data: (members) {
              final techs = members
                  .where((m) => m.role == 'TECHNICIAN' && m.status == 'ACTIVE')
                  .toList(growable: false);
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ChoiceChip(
                    key: const Key('setup-technician-unassigned'),
                    label: t(WorkshopAdminKeys.jobsAssignLater),
                    selected: form.technicianId == null,
                    onTap: () => onTechChanged(null),
                  ),
                  for (final tech in techs)
                    _ChoiceChip(
                      key: Key('setup-technician-${tech.userId}'),
                      label: tech.displayName,
                      selected: form.technicianId == tech.userId,
                      onTap: () => onTechChanged(tech.userId),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            t(WorkshopAdminKeys.jobsWhenTitle),
            style: type.meta.copyWith(color: WsPalette.ink),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ChoiceChip(
                key: const Key('setup-start-now'),
                label: t(WorkshopAdminKeys.jobsSetupStartNow),
                selected: form.scheduledAt == null,
                onTap: onStartNow,
              ),
              _ChoiceChip(
                key: const Key('setup-schedule-later'),
                label: form.scheduledAt == null
                    ? t(WorkshopAdminKeys.jobsSetupScheduled)
                    : '${t(WorkshopAdminKeys.jobsSetupScheduled)} · ${WorkshopClock.formatInstantWithZone(context, form.scheduledAt!.toIso8601String())}',
                selected: form.scheduledAt != null,
                onTap: onOpenSchedule,
              ),
            ],
          ),
          const SizedBox(height: 14),
          WsField(
            key: const Key('setup-duration'),
            label: t(WorkshopAdminKeys.jobsDurationMinutes),
            controller: form.durationMinutes,
            focusNode: durationFocus,
            errorText: durationError,
          ),
          const SizedBox(height: 16),
          langSection,
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: WsPalette.sunken,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: WsPalette.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t(WorkshopAdminKeys.consentPublicLink),
                        style: type.body.copyWith(
                          color: WsPalette.ink,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        consentCaption,
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                    ],
                  ),
                ),
                Switch(
                  key: const Key('setup-consent-switch'),
                  value: form.consentGranted,
                  activeThumbColor: WsPalette.card,
                  activeTrackColor: WsPalette.accent,
                  onChanged: onConsentChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.isEdit,
    required this.form,
    required this.job,
    required this.selectedTemplate,
    required this.selectedTech,
    required this.languages,
  });

  final bool isEdit;
  final WizardFormState form;
  final CleanJob? job;
  final AvailableTemplate? selectedTemplate;
  final StaffMember? selectedTech;
  final List<WorkshopLanguage>? languages;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final vehicle =
        '${form.vehicleMake.text.trim()} ${form.vehicleModel.text.trim()}'
            .trim();
    final langLabel = reportLanguageLabel(languages, form.preferredLanguage);

    return WsSurface(
      key: const Key('setup-review-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsSetupReview)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SummaryRow(
            label: t(WorkshopAdminKeys.jobsCustomer),
            value: form.customerName.text.trim().isEmpty
                ? '—'
                : form.customerName.text.trim(),
          ),
          _SummaryRow(
            label: t(WorkshopAdminKeys.jobsVehicle),
            value: vehicle.isEmpty ? '—' : vehicle,
          ),
          _SummaryRow(
            label: t(WorkshopAdminKeys.jobsSetupInspection),
            value: isEdit
                ? (job?.templateName ?? '—')
                : (selectedTemplate?.name ?? '—'),
          ),
          if (!isEdit)
            _SummaryRow(
              label: t(WorkshopAdminKeys.jobsTechnician),
              value:
                  selectedTech?.displayName ??
                  t(WorkshopAdminKeys.jobsAssignLater),
            ),
          _SummaryRow(
            label: t(WorkshopAdminKeys.jobsFieldPreferredLanguage),
            value: langLabel,
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.isEdit,
    required this.form,
    required this.job,
    required this.selectedTemplate,
    required this.selectedTech,
    required this.languages,
    required this.primaryLabel,
    required this.busy,
    required this.onSubmit,
    required this.showPrimaryInCard,
    required this.collapsed,
    required this.onToggleCollapsed,
  });

  final bool isEdit;
  final WizardFormState form;
  final CleanJob? job;
  final AvailableTemplate? selectedTemplate;
  final StaffMember? selectedTech;
  final List<WorkshopLanguage>? languages;
  final String primaryLabel;
  final bool busy;
  final VoidCallback? onSubmit;
  final bool showPrimaryInCard;
  final bool collapsed;
  final VoidCallback onToggleCollapsed;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final vehicle =
        '${form.vehicleMake.text.trim()} ${form.vehicleModel.text.trim()}'
            .trim();
    final customer = form.customerName.text.trim();

    return WsSurface(
      key: const Key('setup-summary-card'),
      header: InkWell(
        onTap: showPrimaryInCard ? null : onToggleCollapsed,
        child: Row(
          children: [
            Expanded(
              child: WsSectionHeader(
                title: t(WorkshopAdminKeys.jobsSetupSummary),
              ),
            ),
            if (!showPrimaryInCard)
              Icon(
                collapsed ? Icons.expand_more : Icons.expand_less,
                color: WsPalette.muted,
              ),
          ],
        ),
      ),
      child: collapsed
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _SummaryRow(
                  label: t(WorkshopAdminKeys.jobsCustomer),
                  value: customer.isEmpty ? '—' : customer,
                ),
                _SummaryRow(
                  label: t(WorkshopAdminKeys.jobsVehicle),
                  value: vehicle.isEmpty ? '—' : vehicle,
                ),
                _SummaryRow(
                  label: t(WorkshopAdminKeys.jobsSetupInspection),
                  value: isEdit
                      ? (job?.templateName ?? '—')
                      : (selectedTemplate?.name ?? '—'),
                ),
                if (!isEdit)
                  _SummaryRow(
                    label: t(WorkshopAdminKeys.jobsTechnician),
                    value:
                        selectedTech?.displayName ??
                        t(WorkshopAdminKeys.jobsAssignLater),
                  ),
                _SummaryRow(
                  label: t(WorkshopAdminKeys.jobsFieldPreferredLanguage),
                  value: reportLanguageLabel(languages, form.preferredLanguage),
                ),
                if (showPrimaryInCard) ...[
                  const SizedBox(height: 12),
                  WsButton(
                    key: const Key('setup-submit-button'),
                    label: primaryLabel,
                    variant: WsButtonVariant.primary,
                    loading: busy,
                    expand: true,
                    onPressed: onSubmit,
                  ),
                ],
              ],
            ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: type.body.copyWith(
                color: WsPalette.ink,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageChoiceRow extends ConsumerWidget {
  const _LanguageChoiceRow({
    required this.selected,
    required this.languages,
    required this.onChanged,
  });

  final String selected;
  final List<WorkshopLanguage>? languages;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final options = reportLanguageOptions(languages, preferred: selected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t(WorkshopAdminKeys.jobsFieldPreferredLanguage),
          style: context.wsType.meta.copyWith(color: WsPalette.ink),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final opt in options)
              _ChoiceChip(
                key: Key('setup-language-${opt.code}'),
                label: opt.label,
                selected: selected == opt.code,
                onTap: () => onChanged(opt.code),
              ),
          ],
        ),
      ],
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.values,
    required this.selected,
    required this.keyPrefix,
    required this.onSelected,
  });

  final String label;
  final List<String> values;
  final String selected;
  final String keyPrefix;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: context.wsType.meta.copyWith(color: WsPalette.ink)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in values)
              _ChoiceChip(
                key: Key('$keyPrefix-$v'),
                label: v,
                selected: selected == v,
                onTap: () => onSelected(v),
              ),
          ],
        ),
      ],
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(WsShape.pill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? WsPalette.accent : WsPalette.card,
            borderRadius: BorderRadius.circular(WsShape.pill),
            border: Border.all(
              color: selected ? WsPalette.accent : WsPalette.border,
            ),
          ),
          child: Text(
            label,
            style: type.meta.copyWith(
              color: selected ? WsPalette.onAccent : WsPalette.ink,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _TemplatePickerSheet extends StatefulWidget {
  const _TemplatePickerSheet({
    required this.templates,
    required this.selectedId,
  });

  final List<AvailableTemplate> templates;
  final String? selectedId;

  @override
  State<_TemplatePickerSheet> createState() => _TemplatePickerSheetState();
}

class _TemplatePickerSheetState extends State<_TemplatePickerSheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final filtered = widget.templates
        .where((item) {
          if (_query.isEmpty) return true;
          return item.name.toLowerCase().contains(_query.toLowerCase());
        })
        .toList(growable: false);

    return WsSheet(
      key: const Key('setup-template-sheet'),
      title: t(WorkshopAdminKeys.jobsSetupInspection),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WsField(
            key: const Key('setup-template-search'),
            label: t(WorkshopAdminKeys.jobsTemplatesAvailable),
            controller: _search,
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < filtered.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _TemplateOptionTile(
              key: Key('setup-sheet-template-${filtered[i].versionId}'),
              template: filtered[i],
              selected: filtered[i].versionId == widget.selectedId,
              onTap: () => Navigator.of(context).pop(filtered[i].versionId),
            ),
          ],
        ],
      ),
    );
  }
}

class _SchedulePickerSheet extends StatefulWidget {
  const _SchedulePickerSheet({
    required this.initial,
    required this.durationController,
    this.now,
  });

  final DateTime? initial;
  final TextEditingController durationController;
  final DateTime Function()? now;

  @override
  State<_SchedulePickerSheet> createState() => _SchedulePickerSheetState();
}

class _SchedulePickerSheetState extends State<_SchedulePickerSheet> {
  late DateTime _wall;

  @override
  void initState() {
    super.initState();
    final current = (widget.now ?? DateTime.now)();
    final now = WorkshopClock.wallTime(current.toUtc().toIso8601String())!;
    _wall = widget.initial == null
        ? now.add(const Duration(hours: 1))
        : WorkshopClock.wallTime(widget.initial!.toIso8601String())!;
  }

  Future<void> _pickDate() async {
    final current = (widget.now ?? DateTime.now)();
    final now = WorkshopClock.wallTime(current.toUtc().toIso8601String())!;
    final date = await showDatePicker(
      context: context,
      initialDate: _wall,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date != null && mounted) {
      setState(() {
        _wall = DateTime(
          date.year,
          date.month,
          date.day,
          _wall.hour,
          _wall.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_wall),
    );
    if (time != null && mounted) {
      setState(() {
        _wall = DateTime(
          _wall.year,
          _wall.month,
          _wall.day,
          time.hour,
          time.minute,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final instant = WorkshopClock.instantFromWall(_wall);

    return WsSheet(
      key: const Key('setup-schedule-sheet'),
      title: t(WorkshopAdminKeys.jobsSetupScheduled),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WsLtrText(
            WorkshopClock.formatInstantWithZone(
              context,
              instant.toUtc().toIso8601String(),
            ),
            style: context.wsType.cardTitle.copyWith(color: WsPalette.ink),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: WsButton(
                  key: const Key('setup-schedule-pick-date'),
                  label: t(WorkshopAdminKeys.jobsPickDateTime),
                  variant: WsButtonVariant.tonal,
                  onPressed: _pickDate,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: WsButton(
                  key: const Key('setup-schedule-pick-time'),
                  label:
                      '${_wall.hour.toString().padLeft(2, '0')}:${_wall.minute.toString().padLeft(2, '0')}',
                  variant: WsButtonVariant.tonal,
                  onPressed: _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          WsField(
            label: t(WorkshopAdminKeys.jobsDurationMinutes),
            controller: widget.durationController,
          ),
        ],
      ),
      actions: Row(
        children: [
          Expanded(
            child: WsButton(
              label: t(WorkshopAdminKeys.jobsClearSchedule),
              variant: WsButtonVariant.ghost,
              onPressed: () =>
                  Navigator.of(context).pop((scheduledAt: null, clear: true)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: WsButton(
              key: const Key('setup-schedule-apply'),
              label: t(WorkshopAdminKeys.save),
              variant: WsButtonVariant.primary,
              onPressed: () =>
                  Navigator.of(context)
                      .pop((scheduledAt: instant, clear: false)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupSkeleton extends StatelessWidget {
  const _SetupSkeleton({required this.onBack, required this.title});

  final VoidCallback onBack;
  final String title;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.gutter.add(
            const EdgeInsetsDirectional.symmetric(vertical: 24),
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SetupHeader(
                  title: title,
                  reference: '',
                  statusInfo: null,
                  onBack: onBack,
                ),
                const SizedBox(height: 20),
                const WsSkeleton(lines: 4),
                const SizedBox(height: 16),
                const WsSkeleton(lines: 5),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

AvailableTemplate? _findTemplate(List<AvailableTemplate>? list, String? id) {
  if (list == null || id == null || id.isEmpty) return null;
  for (final item in list) {
    if (item.versionId == id) return item;
  }
  return null;
}

StaffMember? _findTech(List<StaffMember>? list, String? id) {
  if (list == null || id == null || id.isEmpty) return null;
  for (final item in list) {
    if (item.userId == id) return item;
  }
  return null;
}

({String label, WsTone tone}) _resolveStatus(
  UiStrings t,
  List<ReferenceRecord> statuses,
  String code,
) {
  final record = referenceRecordFor(statuses, code);
  if (record != null) {
    final label =
        referenceLabelFor(record, strings: t) ??
        humanizeReferenceCode(record.code);
    return (label: label, tone: wsToneFromString(record.tone));
  }
  return (label: humanizeReferenceCode(code), tone: WsTone.neutral);
}
