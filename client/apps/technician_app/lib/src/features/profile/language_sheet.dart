import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Language picker sheet (T7): every bundled language (native name +
/// code + RTL/LTR pill), a check on the active one. Selecting applies
/// immediately through the bundled controller (which persists the choice
/// locally and syncs best-effort), then closes with a toast. No free text
/// and no invented languages — the list is the bundled constant (L2-03).
Future<void> showLanguageSheet(BuildContext context, WidgetRef ref) {
  return showTorqueModal<void>(
    context: context,
    builder: (sheetContext) => LanguageSheet(
      onSelected: (code, displayName) async {
        await ref
            .read(technicianBundledLocaleProvider.notifier)
            .setLanguage(code);
        if (!sheetContext.mounted) {
          return;
        }
        Navigator.of(sheetContext).pop();
        if (context.mounted) {
          showAppSnackBar(context, message: displayName);
        }
      },
    ),
  );
}

class LanguageSheet extends ConsumerWidget {
  const LanguageSheet({required this.onSelected, super.key});

  final Future<void> Function(String code, String displayName) onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    // L4-01: the organisation subset only (all bundled languages when no
    // scope is known) with a never-blank effective selection.
    final scope = ref.watch(bundledLanguageScopeProvider);
    final activeLanguage = bundledEffectiveCode(
      ref.watch(technicianBundledLocaleProvider),
      allowedCodes: scope.allowedCodes,
      defaultCode: scope.defaultCode,
    );
    final languages = bundledLanguagesFor(scope.allowedCodes);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s16,
        TorqueTokens.s20,
        TorqueTokens.s16,
        TorqueTokens.s12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t(TechnicianKeys.settingsLanguage), style: type.section),
          const SizedBox(height: TorqueTokens.s12),
          for (final language in languages)
            Semantics(
              selected: language.code == activeLanguage,
              label: language.nativeName,
              child: Material(
                color: TorquePalette.transparent,
                child: InkWell(
                  key: ValueKey<String>('profile-language-${language.code}'),
                  onTap: () => onSelected(language.code, language.nativeName),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: TorqueTokens.s8,
                      vertical: TorqueTokens.s8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                language.nativeName,
                                style: type.cardTitle,
                                maxLines: 2,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                language.code.toUpperCase(),
                                style: type.meta
                                    .copyWith(color: TorquePalette.muted)
                                    .tabular(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: TorqueTokens.s8),
                        TorquePill(
                          label: language.isRtl ? 'RTL' : 'LTR',
                          tone: language.isRtl
                              ? TorquePillTone.signal
                              : TorquePillTone.neutral,
                        ),
                        const SizedBox(width: TorqueTokens.s8),
                        SizedBox(
                          width: 24,
                          child: language.code == activeLanguage
                              ? const ExcludeSemantics(
                                  child: Icon(
                                    Icons.check_rounded,
                                    size: 20,
                                    color: TorquePalette.accent,
                                  ),
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: TorqueTokens.s8),
        ],
      ),
    );
  }
}
