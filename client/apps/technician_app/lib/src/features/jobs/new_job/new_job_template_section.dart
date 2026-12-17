import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_errors.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_models.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_sections.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// JC-06: template picker and the blocked state it shares with the create
/// response. Split from new_job_sections.dart to respect the 400-line cap.

/// The blocked state shared by the template load and the create response:
/// a 403 `JOB_CREATE_DISABLED` means the branch switch or the per-technician
/// override is off (JC-04), so the technician is told who can turn it back on.
class NewJobBlockedPanel extends StatelessWidget {
  const NewJobBlockedPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return TorqueEmpty(
      key: const Key('new-job-blocked'),
      icon: Icons.lock_outline,
      title: t(TechnicianKeys.blocked),
      message: t(TechnicianKeys.technicianContactAdmin),
    );
  }
}

/// Template picker: loading skeleton, empty explanation, retryable error,
/// blocked state, or one selectable tile per self-service template.
class NewJobTemplateSection extends StatelessWidget {
  const NewJobTemplateSection({
    required this.templates,
    required this.selectedId,
    required this.errorText,
    required this.onSelect,
    required this.onRetry,
    super.key,
  });

  final AsyncValue<List<SelfServiceTemplate>> templates;
  final String? selectedId;
  final String? errorText;
  final ValueChanged<SelfServiceTemplate> onSelect;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return NewJobSectionCard(
      title: t(TechnicianKeys.jobsCreateStepTemplate),
      child: _body(t),
    );
  }

  Widget _body(UiStrings t) {
    if (templates.hasError) {
      final error = templates.error;
      if (error is AppFailure && isCreateBlocked(error)) {
        return const NewJobBlockedPanel();
      }
      return TorqueError(
        key: const Key('new-job-templates-error'),
        message: t(TechnicianKeys.genericError),
        retryLabel: t(TechnicianKeys.retryAction),
        onRetry: onRetry,
      );
    }
    if (!templates.hasValue) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TorqueSkeleton(height: 64),
          SizedBox(height: TorqueTokens.s8),
          TorqueSkeleton(height: 64),
        ],
      );
    }
    final items = templates.value ?? const <SelfServiceTemplate>[];
    if (items.isEmpty) {
      return TorqueEmpty(
        key: const Key('new-job-templates-empty'),
        icon: Icons.assignment_outlined,
        title: t(TechnicianKeys.templatesEmptyTitle),
        message: t(TechnicianKeys.technicianContactAdmin),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (errorText != null) ...[
          TorqueBanner(message: errorText!, tone: TorqueBannerTone.danger),
          const SizedBox(height: TorqueTokens.s12),
        ],
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: TorqueTokens.s8),
          _TemplateTile(
            template: items[i],
            selected: items[i].versionId == selectedId,
            onTap: () => onSelect(items[i]),
          ),
        ],
      ],
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({
    required this.template,
    required this.selected,
    required this.onTap,
  });

  final SelfServiceTemplate template;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final versionLabel = 'v${template.versionNo}';
    final itemsLabel = t(TechnicianKeys.technicianItemRequiredCount, {
      'count': '${template.itemCount}',
    });
    return Material(
      color: TorquePalette.transparent,
      child: InkWell(
        key: Key('new-job-template-${template.versionId}'),
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
          decoration: BoxDecoration(
            color: selected
                ? TorquePalette.accentSoft
                : TorquePalette.surfaceSunken,
            borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
            border: Border.all(
              color: selected ? TorquePalette.accent : TorquePalette.border,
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
                      style: type.section.copyWith(color: TorquePalette.ink),
                      maxLines: 2,
                    ),
                    const SizedBox(height: TorqueTokens.s4),
                    Wrap(
                      spacing: TorqueTokens.s8,
                      runSpacing: TorqueTokens.s4,
                      children: [
                        Text(
                          versionLabel,
                          style: type.meta.copyWith(color: TorquePalette.muted),
                        ),
                        Text(
                          itemsLabel,
                          style: type.meta.copyWith(color: TorquePalette.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 22,
                color: selected ? TorquePalette.accent : TorquePalette.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
