import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'sync_diff.dart';

/// Two-column SERVER | YOURS diff card (T6): served field labels on
/// top, both values beneath, changed fields highlighted in the amber
/// signal wash. Values are the parsed human strings from
/// [buildConflictDiff] — never raw JSON or payload keys.
class ConflictDiffCard extends StatelessWidget {
  const ConflictDiffCard({
    required this.fields,
    required this.serverTitle,
    required this.yoursTitle,
    this.changedLabel,
    super.key,
  });

  final List<ConflictFieldDiff> fields;
  final String serverTitle;
  final String yoursTitle;

  /// FIX.4: "N changed" header count over the highlighted rows.
  final String? changedLabel;

  Widget _value(BuildContext context, ConflictFieldDiff field, String value) {
    final type = context.torque.type;
    final style = field.ltr ? type.body.tabular() : type.bodySm;
    return Directionality(
      textDirection: field.ltr ? TextDirection.ltr : Directionality.of(context),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(value, style: style.copyWith(color: TorquePalette.ink)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return TorqueSurface(
      key: const Key('conflict-diff-card'),
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              TorqueTokens.s16,
              TorqueTokens.s12,
              TorqueTokens.s16,
              TorqueTokens.s12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        serverTitle.toUpperCase(),
                        style: type.eyebrow,
                        maxLines: 2,
                      ),
                    ),
                    const SizedBox(width: TorqueTokens.s12),
                    Expanded(
                      child: Text(
                        yoursTitle.toUpperCase(),
                        style: type.eyebrow,
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),
                if (changedLabel != null) ...[
                  const SizedBox(height: TorqueTokens.s4),
                  Text(
                    changedLabel!,
                    key: const Key('conflict-diff-changed-count'),
                    style: type.eyebrow.copyWith(
                      color: TorquePalette.warning,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: TorquePalette.border),
          for (var i = 0; i < fields.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: TorquePalette.border,
                indent: TorqueTokens.s16,
                endIndent: TorqueTokens.s16,
              ),
            Container(
              key: ValueKey<String>('conflict-field-$i'),
              color: fields[i].changed
                  ? TorquePalette.warningSoft
                  : TorquePalette.transparent,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: TorqueTokens.s16,
                vertical: TorqueTokens.s12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(fields[i].label, style: type.eyebrow, maxLines: 2),
                  const SizedBox(height: TorqueTokens.s4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _value(
                          context,
                          fields[i],
                          fields[i].serverValue,
                        ),
                      ),
                      const SizedBox(width: TorqueTokens.s12),
                      Expanded(
                        child: _value(context, fields[i], fields[i].yoursValue),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
