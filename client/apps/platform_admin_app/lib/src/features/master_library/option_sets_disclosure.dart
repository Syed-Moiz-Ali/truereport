import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_tokens.dart';
import 'option_sets_logic.dart';

/// Progressive-disclosure container of the detail pane's metadata.
class OptionSetDetailsDisclosure extends StatelessWidget {
  const OptionSetDetailsDisclosure({
    super.key,
    required this.open,
    required this.onToggle,
    required this.child,
  });

  final bool open;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return Container(
      decoration: BoxDecoration(
        color: PtPalette.sunken,
        borderRadius: BorderRadius.circular(PtShape.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('option-set-details-toggle'),
            onTap: onToggle,
            borderRadius: BorderRadius.circular(PtShape.control),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings(CommonKeys.labelDetails),
                      style: type.meta.copyWith(
                        fontWeight: FontWeight.w600,
                        color: PtPalette.ink,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: const Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: PtPalette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            alignment: AlignmentDirectional.topCenter,
            child: open
                ? Padding(
                    key: const Key('option-set-details-body'),
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      14,
                      0,
                      14,
                      12,
                    ),
                    child: child,
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Dependency metadata of one set: identity, order, domain and translation
/// coverage. Kept out of the table so rows stay scannable.
class OptionSetDetailsBody extends ConsumerWidget {
  const OptionSetDetailsBody({super.key, required this.set});

  final OptionSet set;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final translated = optionSetTranslatedLanguages(set);
    final targets = optionSetTranslationTargets;

    Widget row(String label, Widget value) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: type.micro)),
          Expanded(child: value),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row(
          strings(PlatformAdminKeys.fieldIssueCode),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(set.code, style: type.meta),
          ),
        ),
        row(
          strings(PlatformAdminKeys.fieldCategoryOrder),
          Text('${set.sortOrder}', style: type.meta),
        ),
        if (set.domainKey.isNotEmpty)
          row(
            strings(PlatformAdminKeys.fieldIssueOptionSet),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(set.domainKey, style: type.meta),
            ),
          ),
        if (set.isTenantOwned)
          row(
            strings(PlatformAdminKeys.activityEntityWorkshop),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(set.organisationId, style: type.meta),
            ),
          ),
        row(
          strings(PlatformAdminKeys.pageTranslationReviewTitle),
          Text('$translated/$targets', style: type.meta),
        ),
      ],
    );
  }
}
