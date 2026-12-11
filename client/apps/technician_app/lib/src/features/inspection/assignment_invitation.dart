import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Assignment acceptance / decline screen shown when a job is INVITED.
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
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TorquePalette.transparent,
      builder: (sheetContext) {
        var sheetBusy = false;
        String? fieldError;
        String? submitError;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final pit = context.pit;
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

            return PitDecisionSheet(
              eyebrow: widget.job.reference,
              title: t(TechnicianKeys.technicianJobDecline),
              heightFactor: 0.55,
              wrapContent: true,
              onClose: sheetBusy
                  ? () {}
                  : () => Navigator.of(sheetContext).pop(),
              footer: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PitButton(
                    key: const Key('assignment-decline-confirm'),
                    label: t(TechnicianKeys.technicianJobDeclineJob),
                    variant: PitButtonVariant.danger,
                    expand: true,
                    loading: sheetBusy,
                    onPressed: sheetBusy ? null : submitDecline,
                  ),
                  SizedBox(height: pit.space.s8),
                  PitButton(
                    key: const Key('assignment-decline-cancel'),
                    label: t(TechnicianKeys.cancel),
                    variant: PitButtonVariant.text,
                    expand: true,
                    onPressed: sheetBusy
                        ? null
                        : () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      queueVehicleLabel(widget.job),
                      textAlign: Directionality.of(context) == TextDirection.rtl
                          ? TextAlign.right
                          : TextAlign.left,
                      style: pit.type.title,
                    ),
                  ),
                  SizedBox(height: pit.space.s12),
                  PitField(
                    key: const Key('assignment-decline-reason'),
                    label: t(TechnicianKeys.assignmentDeclineReason),
                    controller: _reason,
                    maxLength: 255,
                    enabled: !sheetBusy,
                    error: fieldError,
                  ),
                  if (submitError != null) ...[
                    SizedBox(height: pit.space.s12),
                    PitNote(
                      tone: PitTone.danger,
                      icon: Icons.error_outline,
                      message: submitError!,
                    ),
                  ],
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
    final pit = context.pit;
    final job = widget.job;
    final vehicle = queueVehicleLabel(job);
    final plate = (job.vehiclePlate ?? '').trim();
    final meta = [
      if (job.customerName.trim().isNotEmpty) job.customerName.trim(),
      job.reference,
    ].join(' · ');

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            PitTopBar(
              title: t(TechnicianKeys.technicianJobInvitationTitle),
              leading: PitIconButton(
                icon: Icons.arrow_back,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.all(pit.space.s16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: PitTokens.widthForm,
                    ),
                    child: PitCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t(TechnicianKeys.jobDetailAssignment),
                            style: pit.type.eyebrow,
                          ),
                          SizedBox(height: pit.space.s8),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              vehicle,
                              textAlign:
                                  Directionality.of(context) == TextDirection.rtl
                                  ? TextAlign.right
                                  : TextAlign.left,
                              style: pit.type.page,
                            ),
                          ),
                          SizedBox(height: pit.space.s8),
                          Wrap(
                            spacing: pit.space.s8,
                            runSpacing: pit.space.s8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (plate.isNotEmpty) PitPlate(plate: plate),
                              if (meta.isNotEmpty)
                                Text(meta, style: pit.type.meta),
                            ],
                          ),
                          SizedBox(height: pit.space.s16),
                          PitNote(
                            tone: PitTone.info,
                            icon: Icons.assignment_outlined,
                            message: t(TechnicianKeys.assignmentInvitation),
                          ),
                          if (_error != null) ...[
                            SizedBox(height: pit.space.s12),
                            PitNote(
                              tone: PitTone.danger,
                              icon: Icons.error_outline,
                              message: _error!,
                            ),
                          ],
                          SizedBox(height: pit.space.s20),
                          PitButton(
                            key: const Key('assignment-accept'),
                            label: t(TechnicianKeys.technicianJobAccept),
                            expand: true,
                            loading: _busy,
                            onPressed: _busy ? null : _accept,
                          ),
                          SizedBox(height: pit.space.s16),
                          const PitDivider(),
                          SizedBox(height: pit.space.s12),
                          PitButton(
                            key: const Key('assignment-decline'),
                            label: t(TechnicianKeys.technicianJobDecline),
                            variant: PitButtonVariant.dangerText,
                            expand: true,
                            onPressed: _busy ? null : _openDeclineSheet,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
