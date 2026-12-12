import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/staff/staff_form_rules.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// One to two letter monogram; Arabic-script names get a single letter.
String staffInitials(String displayName) {
  final parts = displayName
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return '';
  final first = parts.first.characters.first;
  if (!RegExp(r'[A-Za-z]').hasMatch(first)) return first;
  if (parts.length == 1) return first.toUpperCase();
  return (first + parts[1].characters.first).toUpperCase();
}

/// 40 px (or custom [size]) avatar initials tile.
class StaffAvatarTile extends StatelessWidget {
  const StaffAvatarTile({
    required this.name,
    this.size = 40,
    super.key,
  });

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: WsPalette.accentSoft,
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Text(
          staffInitials(name),
          maxLines: 1,
          style: (size >= 52 ? type.section : type.cardTitle).copyWith(
            color: WsPalette.accent,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Served role label from `enumsProvider('role')`.
String staffRoleLabel(WidgetRef ref, UiStrings t, String role) =>
    referenceStatusText(
      ref.watch(enumsProvider('role')).value,
      role,
      strings: t,
    );

/// Served account status label + tone from `statusesProvider('workshop')`.
({String label, WsTone tone}) staffStatusBadge(
  WidgetRef ref,
  UiStrings t,
  String status,
) {
  final records = ref.watch(statusesProvider('workshop')).value;
  final record = referenceRecordFor(records, status);
  if (record != null) {
    final label =
        referenceLabelFor(record, strings: t) ??
        humanizeReferenceCode(record.code);
    return (label: label, tone: wsToneFromString(record.tone));
  }
  return (label: humanizeReferenceCode(status), tone: WsTone.neutral);
}

/// Live password strength meter matching the 12-128 mixed-case/digit/symbol rule.
class StaffPasswordStrengthMeter extends StatelessWidget {
  const StaffPasswordStrengthMeter({required this.password, super.key});

  final String password;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final checks = <bool>[
      password.length >= 12 && password.length <= 128,
      RegExp('[A-Z]').hasMatch(password) && RegExp('[a-z]').hasMatch(password),
      RegExp('[0-9]').hasMatch(password),
      RegExp('[^A-Za-z0-9]').hasMatch(password),
    ];
    final passed = checks.where((c) => c).length;
    final acceptable = staffPasswordAcceptable(password);
    final barColor = password.isEmpty
        ? WsPalette.border
        : acceptable
        ? WsPalette.success
        : passed >= 2
        ? WsPalette.warning
        : WsPalette.danger;

    return Column(
      key: const Key('staff-password-meter'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i < passed ? barColor : WsPalette.border,
                    borderRadius: BorderRadius.circular(WsShape.pill),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                t(WorkshopAdminKeys.passwordPolicy),
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            ),
            const SizedBox(width: 8),
            WsLtrText(
              '$passed/4',
              style: type.meta.copyWith(
                color: acceptable ? WsPalette.success : WsPalette.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
