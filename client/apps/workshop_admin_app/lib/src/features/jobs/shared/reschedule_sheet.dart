import 'package:flutter/material.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';
import 'package:l10n/ui_strings.dart';

import '../../../workshop_job_models.dart';

Future<({DateTime start, int duration, String reason})?> showRescheduleSheet(
  BuildContext context,
  CleanJob job,
) => showModalBottomSheet<({DateTime start, int duration, String reason})>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _RescheduleSheet(job: job),
);

class _RescheduleSheet extends StatefulWidget {
  const _RescheduleSheet({required this.job});
  final CleanJob job;
  @override
  State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
  final _duration = TextEditingController();
  final _reason = TextEditingController();
  DateTime? _start;
  String? _error;
  @override
  void initState() {
    super.initState();
    _duration.text = widget.job.durationMinutes?.toString() ?? '';
    _start = DateTime.tryParse(widget.job.scheduledAt ?? '');
  }

  @override
  void dispose() {
    _duration.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = WorkshopClock.wallTime(
      DateTime.now().toUtc().toIso8601String(),
    )!;
    final initial = _start == null
        ? now
        : WorkshopClock.wallTime(_start!.toIso8601String())!;
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? initial : now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time != null && mounted) {
      setState(
        () => _start = WorkshopClock.instantFromWall(
          DateTime(date.year, date.month, date.day, time.hour, time.minute),
        ),
      );
    }
  }

  void _save() {
    final t = UiStrings.of(context);
    final minutes = int.tryParse(_duration.text.trim());
    if (_start == null || !_start!.isAfter(DateTime.now())) {
      setState(() => _error = t(WorkshopAdminKeys.jobsScheduleRequired));
      return;
    }
    if (minutes == null || minutes <= 0) {
      setState(() => _error = t(WorkshopAdminKeys.jobsDurationInvalid));
      return;
    }
    if (_reason.text.trim().isEmpty) {
      setState(() => _error = t(WorkshopAdminKeys.requiredField));
      return;
    }
    Navigator.pop(context, (
      start: _start!,
      duration: minutes,
      reason: _reason.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(WorkshopAdminKeys.jobsReschedule),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.calendar_month),
              label: Text(
                _start == null
                    ? t(WorkshopAdminKeys.jobsScheduleLater)
                    : WorkshopClock.formatInstantWithZone(
                        context,
                        _start!.toIso8601String(),
                      ),
              ),
            ),
            TextField(
              controller: _duration,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: t(WorkshopAdminKeys.jobsDurationMinutes),
              ),
            ),
            TextField(
              controller: _reason,
              maxLength: 255,
              decoration: InputDecoration(
                labelText: t(WorkshopAdminKeys.jobsChangeReason),
              ),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t(WorkshopAdminKeys.cancel)),
            ),
            FilledButton(
              onPressed: _save,
              child: Text(t(WorkshopAdminKeys.save)),
            ),
          ],
        ),
      ),
    );
  }
}
