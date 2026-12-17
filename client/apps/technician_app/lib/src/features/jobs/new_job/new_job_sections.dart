import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// JC-06 New Job form sections: shared card recipe, choice chips, schedule
/// and consent. Split from the page to respect the 400-line UI cap.

/// The one title recipe for every form card.
class NewJobSectionCard extends StatelessWidget {
  const NewJobSectionCard({
    required this.title,
    required this.child,
    this.trailing,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return TorqueSurface(
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: TorqueSectionHeader(title: title)),
              ?trailing,
            ],
          ),
          const SizedBox(height: TorqueTokens.s12),
          child,
        ],
      ),
    );
  }
}

/// One labelled chip row. Values are server wire codes (behaviour data, not
/// UI copy) rendered in a readable case; the label comes from l10n.
class NewJobChoiceChips extends StatelessWidget {
  const NewJobChoiceChips({
    required this.values,
    required this.selected,
    required this.onSelected,
    required this.keyPrefix,
    this.label,
    this.errorText,
    super.key,
  });

  final String? label;
  final List<String> values;
  final String selected;
  final ValueChanged<String> onSelected;
  final String keyPrefix;
  final String? errorText;

  static String _pretty(String value) {
    if (value.length <= 3) return value;
    return value[0] + value.substring(1).toLowerCase().replaceAll('_', ' ');
  }

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null && label!.isNotEmpty) ...[
          Text(
            label!,
            style: type.meta.copyWith(
              color: TorquePalette.ink2,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: TorqueTokens.s8),
        ],
        Wrap(
          spacing: TorqueTokens.s8,
          runSpacing: TorqueTokens.s8,
          children: [
            for (final value in values)
              Material(
                color: value == selected
                    ? TorquePalette.accentSoft
                    : TorquePalette.surfaceSunken,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
                child: InkWell(
                  key: Key('$keyPrefix-$value'),
                  borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
                  onTap: () => onSelected(value),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: TorqueTokens.minTapTarget,
                    ),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: TorqueTokens.s16,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _pretty(value),
                      style: type.button.copyWith(
                        color: value == selected
                            ? TorquePalette.accent
                            : TorquePalette.ink2,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: TorqueTokens.s4),
          Text(
            errorText!,
            style: type.meta.copyWith(color: TorquePalette.danger),
          ),
        ],
      ],
    );
  }
}

/// Customer consent for the inspection. REQUIRED before submit (founder
/// confirmation 2026-12-10): the server rejects a technician create without
/// `consentGranted=true`.
class NewJobConsentSection extends StatelessWidget {
  const NewJobConsentSection({
    required this.granted,
    required this.onChanged,
    this.errorText,
    super.key,
  });

  final bool granted;
  final ValueChanged<bool> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    return NewJobSectionCard(
      title: t(TechnicianKeys.consent),
      trailing: Switch(
        key: const Key('new-job-consent-switch'),
        value: granted,
        activeThumbColor: TorquePalette.surface,
        activeTrackColor: TorquePalette.accent,
        onChanged: onChanged,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            granted
                ? t(TechnicianKeys.consentGranted)
                : t(TechnicianKeys.technicianConsentNotRecorded),
            style: type.bodySm.copyWith(color: TorquePalette.ink2),
          ),
          if (errorText != null) ...[
            const SizedBox(height: TorqueTokens.s4),
            Text(
              errorText!,
              style: type.meta.copyWith(color: TorquePalette.danger),
            ),
          ],
        ],
      ),
    );
  }
}

/// Optional scheduled start. A scheduled job needs a positive duration on the
/// server, so the duration chips appear (and default to 30 minutes) only when
/// a start time is set; "start immediately" sends neither.
class NewJobScheduleSection extends StatelessWidget {
  const NewJobScheduleSection({
    required this.scheduledAt,
    required this.durationMinutes,
    required this.onStartNow,
    required this.onPick,
    required this.onClear,
    required this.onDuration,
    this.errorText,
    super.key,
  });

  final DateTime? scheduledAt;
  final int durationMinutes;
  final VoidCallback onStartNow;
  final VoidCallback onPick;
  final VoidCallback onClear;
  final ValueChanged<int> onDuration;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final localizations = MaterialLocalizations.of(context);
    final type = context.torque.type;
    final start = scheduledAt;
    final startLabel = start == null
        ? null
        : '${localizations.formatMediumDate(start)} · '
              '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(start))}';
    final durations = <(int, UiMessageKey)>[
      (15, TechnicianKeys.fifteenMinutes),
      (30, TechnicianKeys.thirtyMinutes),
      (240, TechnicianKeys.fourHours),
    ];
    return NewJobSectionCard(
      title: t(TechnicianKeys.scheduledAt),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: TorqueTokens.s8,
            runSpacing: TorqueTokens.s8,
            children: [
              TorqueButton(
                key: const Key('new-job-start-now'),
                label: t(TechnicianKeys.jobsStartNow),
                variant: start == null
                    ? TorqueButtonVariant.tonal
                    : TorqueButtonVariant.ghost,
                onPressed: onStartNow,
              ),
              TorqueButton(
                key: const Key('new-job-schedule-later'),
                label: startLabel ?? t(TechnicianKeys.jobsScheduleLater),
                variant: start != null
                    ? TorqueButtonVariant.tonal
                    : TorqueButtonVariant.ghost,
                onPressed: onPick,
              ),
            ],
          ),
          if (errorText != null) ...[
            const SizedBox(height: TorqueTokens.s4),
            Text(
              errorText!,
              style: type.meta.copyWith(color: TorquePalette.danger),
            ),
          ],
          if (start != null) ...[
            const SizedBox(height: TorqueTokens.s8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TorqueButton(
                key: const Key('new-job-clear-schedule'),
                label: t(TechnicianKeys.jobsClearSchedule),
                variant: TorqueButtonVariant.text,
                onPressed: onClear,
              ),
            ),
            const SizedBox(height: TorqueTokens.s12),
            Wrap(
              spacing: TorqueTokens.s8,
              runSpacing: TorqueTokens.s8,
              children: [
                for (final (minutes, key) in durations)
                  Material(
                    color: minutes == durationMinutes
                        ? TorquePalette.accentSoft
                        : TorquePalette.surfaceSunken,
                    borderRadius: BorderRadius.circular(
                      TorqueTokens.radiusPill,
                    ),
                    child: InkWell(
                      key: Key('new-job-duration-$minutes'),
                      borderRadius: BorderRadius.circular(
                        TorqueTokens.radiusPill,
                      ),
                      onTap: () => onDuration(minutes),
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: TorqueTokens.minTapTarget,
                        ),
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: TorqueTokens.s16,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          t(key),
                          style: type.button.copyWith(
                            color: minutes == durationMinutes
                                ? TorquePalette.accent
                                : TorquePalette.ink2,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
