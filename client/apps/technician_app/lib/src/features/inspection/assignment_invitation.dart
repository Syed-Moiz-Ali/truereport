import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';

import '../../inspection_models.dart';
import '../../technician_providers.dart';

/// Assignment decisions require connectivity; inspection drafts remain offline capable after acceptance.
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

  Future<void> _decide(bool accept) async {
    final t = UiStrings.of(context);
    if (!accept && _reason.text.trim().isEmpty) {
      setState(() => _error = t(TechnicianKeys.requiredField));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = ref.read(technicianApiProvider);
      if (accept) {
        await api.acceptAssignment(widget.job.id, widget.job.version);
      } else {
        await api.declineAssignment(
          widget.job.id,
          widget.job.version,
          _reason.text.trim(),
        );
      }
      if (!mounted) return;
      ref.invalidate(technicianChecklistProvider(widget.job.id));
      ref.invalidate(technicianJobPageProvider);
      if (!accept) Navigator.of(context).pop();
    } on Object {
      if (mounted) setState(() => _error = t(TechnicianKeys.genericError));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.job.reference)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t(TechnicianKeys.assignmentInvitation),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                Text('${widget.job.vehicleMake} ${widget.job.vehicleModel}'),
                if (widget.job.scheduledAt != null)
                  Text(widget.job.scheduledAt!),
                const SizedBox(height: 16),
                TextField(
                  controller: _reason,
                  maxLength: 255,
                  decoration: InputDecoration(
                    labelText: t(TechnicianKeys.assignmentDeclineReason),
                  ),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : () => _decide(true),
                  child: Text(t(TechnicianKeys.assignmentAccept)),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _decide(false),
                  child: Text(t(TechnicianKeys.assignmentDecline)),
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
