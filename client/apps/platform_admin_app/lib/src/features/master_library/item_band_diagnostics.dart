import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../ui/pt_palette.dart';
import '../../ui/pt_tokens.dart';
import 'measurement_band_rules.dart';

/// Localized one-line copy for a band diagnostic. Reuses frozen message keys
/// (no new ARB keys) and composes labels around the values involved.
String measurementIssueMessage(
  UiStrings strings,
  MeasurementBandIssue issue, {
  String fieldLabel = '',
}) {
  switch (issue.kind) {
    case MeasurementBandIssueKind.missingUnit:
      return '${strings(PlatformAdminKeys.fieldItemMeasurementUnit)}: '
          '${strings(CommonKeys.validationRequired)}';
    case MeasurementBandIssueKind.unknownUnit:
      return strings(PlatformAdminKeys.legacyUnitPickFromList);
    case MeasurementBandIssueKind.reversedRange:
      return '${strings(PlatformAdminKeys.fieldMeasureMin)} > '
          '${strings(PlatformAdminKeys.fieldMeasureMax)}';
    case MeasurementBandIssueKind.zeroWidthRange:
      return '${strings(PlatformAdminKeys.fieldMeasureMin)} = '
          '${strings(PlatformAdminKeys.fieldMeasureMax)}';
    case MeasurementBandIssueKind.overlap:
      final range =
          '${formatBandNumber(issue.lower ?? 0)} – '
          '${formatBandNumber(issue.upper ?? 0)}';
      return '${strings(PlatformAdminKeys.healthCheckMeasurementBandsDescription)} '
          '($range)';
    case MeasurementBandIssueKind.gap:
      final range =
          '${formatBandNumber(issue.lower ?? 0)} – '
          '${formatBandNumber(issue.upper ?? 0)}';
      final unit = issue.unitCode.trim();
      return '${strings(PlatformAdminKeys.checklistHealthCheckMeasurementBands)}: '
          '$range${unit.isEmpty ? '' : ' $unit'}';
    case MeasurementBandIssueKind.precision:
      return '${strings(PlatformAdminKeys.fieldIssueDecimalPlaces)}: '
          '${issue.allowedDecimals ?? measurementBandDbScale} '
          '(${issue.actualDecimals ?? 0})';
    case MeasurementBandIssueKind.fieldWithoutBand:
      final label = fieldLabel.isEmpty ? issue.fieldCode : fieldLabel;
      return '$label: '
          '${strings(PlatformAdminKeys.checklistHealthCheckMeasurementBands)}';
  }
}

/// Inline error/warning lines for one band row or for the whole list.
class BandIssueList extends StatelessWidget {
  const BandIssueList({
    super.key,
    required this.strings,
    required this.issues,
    this.fieldLabelFor,
  });

  final UiStrings strings;
  final List<MeasurementBandIssue> issues;
  final String Function(String fieldCode)? fieldLabelFor;

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) return const SizedBox.shrink();
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final issue in issues)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  issue.isError
                      ? Icons.error_outline_rounded
                      : Icons.warning_amber_rounded,
                  size: 16,
                  color: issue.isError ? PtPalette.danger : PtPalette.warning,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    measurementIssueMessage(
                      strings,
                      issue,
                      fieldLabel:
                          fieldLabelFor?.call(issue.fieldCode) ??
                          issue.fieldCode,
                    ),
                    style: type.micro.copyWith(
                      color: issue.isError
                          ? PtPalette.danger
                          : PtPalette.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
