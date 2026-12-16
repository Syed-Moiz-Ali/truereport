import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';

import '../../ui/pt_primitives.dart';

/// Per-row translation completeness badge for content listings.
///
/// Uses the row's own `field -> language -> text` overlay (already returned by
/// the list endpoints), so it costs no extra request: a language counts as
/// covered only when every translatable field has text. Missing languages are
/// listed in the tooltip; nothing renders when the row is fully covered.
class TranslationRowBadge extends StatelessWidget {
  const TranslationRowBadge({
    super.key,
    required this.strings,
    required this.translations,
    required this.fields,
  });

  final UiStrings strings;
  final Map<String, Map<String, String>> translations;
  final List<String> fields;

  @override
  Widget build(BuildContext context) {
    final missing = <String>[
      for (final language in bundledLanguages)
        if (language.code != 'en' &&
            !fields.every(
              (field) =>
                  (translations[field]?[language.code] ?? '').trim().isNotEmpty,
            ))
          language.nativeName,
    ];
    if (missing.isEmpty) return const SizedBox.shrink();
    return Tooltip(
      message: missing.join(' · '),
      child: PtPill(
        label: strings(PlatformAdminKeys.pageLanguagesMissingTranslations),
        tone: PtTone.warning,
        showDot: false,
      ),
    );
  }
}
