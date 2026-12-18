import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/bay_job_tile.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Assignment decision sheet shown when a job is INVITED: a contextual
/// bottom sheet over the job route (not a full-screen invitation) with
/// Accept and Decline-with-reason. (Torque rebuild, T8 then T-08.)
class AssignmentInvitation extends ConsumerStatefulWidget {
  const AssignmentInvitation({required this.job, super.key});

  final JobSummary job;

  @override
  ConsumerState<AssignmentInvitation> createState() =>
      _AssignmentInvitationState();
}

class _AssignmentInvitationState extends ConsumerState<AssignmentInvitation> {
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final api = ref.read(technicianApiProvider);
    try {
      await api.acceptAssignment(widget.job.id, widget.job.version);
      ref
        ..invalidate(technicianChecklistProvider(widget.job.id))
        ..invalidate(technicianJobPageProvider);
    } on Object catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _openDeclineSheet() {
    final t = UiStrings.of(context);
    final api = ref.read(technicianApiProvider);
    showTorqueModal<void>(
      context: context,
      builder: (sheetContext) {
        var sheetBusy = false;
        String? fieldError;
        String? submitError;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final type = context.torque.type;
            Future<void> submitDecline() async {
              final text = _reason.text.trim();
              if (text.isEmpty) {
                setSheetState(() {
                  fieldError = t(
                    TechnicianKeys.technicianJobDeclineReasonRequired,
                  );
                });
                return;
              }
              setSheetState(() {
                sheetBusy = true;
                fieldError = null;
                submitError = null;
              });
              try {
                await api.declineAssignment(
                  widget.job.id,
                  widget.job.version,
                  text,
                );
                ref
                  ..invalidate(technicianChecklistProvider(widget.job.id))
                  ..invalidate(technicianJobPageProvider);
                if (sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                }
                if (mounted) {
                  Navigator.of(this.context).pop();
                }
              } on Object catch (e) {
                setSheetState(() {
                  sheetBusy = false;
                  submitError = e.toString();
                });
              }
            }

            return Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                TorqueTokens.s20,
                TorqueTokens.s20,
                TorqueTokens.s20,
                TorqueTokens.s12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.job.reference, style: type.eyebrow),
                  const SizedBox(height: TorqueTokens.s8),
                  Text(
                    t(TechnicianKeys.technicianJobDecline),
                    style: type.section,
                  ),
                  const SizedBox(height: TorqueTokens.s12),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      queueVehicleLabel(widget.job),
                      textAlign: Directionality.of(context) == TextDirection.rtl
                          ? TextAlign.right
                          : TextAlign.left,
                      style: type.section,
                    ),
                  ),
                  const SizedBox(height: TorqueTokens.s12),
                  TorqueField(
                    key: const Key('assignment-decline-reason'),
                    label: t(TechnicianKeys.assignmentDeclineReason),
                    controller: _reason,
                    enabled: !sheetBusy,
                    errorText: fieldError,
                  ),
                  if (submitError != null) ...[
                    const SizedBox(height: TorqueTokens.s12),
                    TorqueBanner(
                      tone: TorqueBannerTone.danger,
                      icon: Icons.error_outline,
                      message: submitError!,
                    ),
                  ],
                  const SizedBox(height: TorqueTokens.s20),
                  Align(
                    alignment: Alignment.center,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TorqueButton(
                        key: const Key('assignment-decline-confirm'),
                        label: t(TechnicianKeys.technicianJobDeclineJob),
                        variant: TorqueButtonVariant.danger,
                        expand: true,
                        loading: sheetBusy,
                        onPressed: sheetBusy ? null : submitDecline,
                      ),
                    ),
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                  Align(
                    alignment: Alignment.center,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TorqueButton(
                        key: const Key('assignment-decline-cancel'),
                        label: t(TechnicianKeys.cancel),
                        variant: TorqueButtonVariant.text,
                        expand: true,
                        onPressed: sheetBusy
                            ? null
                            : () => Navigator.of(sheetContext).pop(),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final job = widget.job;
    final vehicle = queueVehicleLabel(job);
    final plate = (job.vehiclePlate ?? '').trim();
    final meta = [
      if (job.customerName.trim().isNotEmpty) job.customerName.trim(),
      job.reference,
    ].join(' · ');

    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Container(
              decoration: const BoxDecoration(
                color: TorquePalette.surface,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(TorqueTokens.radiusSheet),
                ),
                border: Border(top: BorderSide(color: TorquePalette.border)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  TorqueTokens.s20,
                  TorqueTokens.s12,
                  TorqueTokens.s20,
                  TorqueTokens.s20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: TorqueTokens.sheetGrabberWidth,
                        height: TorqueTokens.sheetGrabberHeight,
                        decoration: BoxDecoration(
                          color: TorquePalette.borderStrong,
                          borderRadius: BorderRadius.circular(
                            TorqueTokens.radiusPill,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: TorqueTokens.s8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            t(TechnicianKeys.technicianJobInvitationTitle),
                            style: type.section,
                            maxLines: 2,
                          ),
                        ),
                        TorqueIconButton(
                          key: const Key('assignment-close'),
                          icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
                          tooltip: MaterialLocalizations.of(context)
                              .backButtonTooltip,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: TorqueTokens.s4),
                    Text(
                      '${t(TechnicianKeys.jobDetailAssignment)} · ${job.reference}',
                      style: type.eyebrow,
                    ),
                    const SizedBox(height: TorqueTokens.s8),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        vehicle,
                        textAlign: rtl ? TextAlign.right : TextAlign.left,
                        style: type.page,
                      ),
                    ),
                    const SizedBox(height: TorqueTokens.s8),
                    Wrap(
                      spacing: TorqueTokens.s8,
                      runSpacing: TorqueTokens.s8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (plate.isNotEmpty) BayPlatePill(text: plate),
                        if (meta.isNotEmpty)
                          Text(
                            meta,
                            style: type.meta.copyWith(
                              color: TorquePalette.muted,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: TorqueTokens.s16),
                    TorqueBanner(
                      tone: TorqueBannerTone.info,
                      icon: Icons.assignment_outlined,
                      message: t(TechnicianKeys.assignmentInvitation),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: TorqueTokens.s12),
                      TorqueBanner(
                        tone: TorqueBannerTone.danger,
                        icon: Icons.error_outline,
                        message: _error!,
                      ),
                    ],
                    const SizedBox(height: TorqueTokens.s20),
                    Align(
                      alignment: Alignment.center,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: TorqueButton(
                          key: const Key('assignment-accept'),
                          label: t(TechnicianKeys.technicianJobAccept),
                          expand: true,
                          loading: _busy,
                          onPressed: _busy ? null : _accept,
                        ),
                      ),
                    ),
                    const SizedBox(height: TorqueTokens.s16),
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: TorquePalette.border,
                    ),
                    const SizedBox(height: TorqueTokens.s12),
                    Align(
                      alignment: Alignment.center,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: TorqueButton(
                          key: const Key('assignment-decline'),
                          label: t(TechnicianKeys.technicianJobDecline),
                          variant: TorqueButtonVariant.danger,
                          expand: true,
                          onPressed: _busy ? null : _openDeclineSheet,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
