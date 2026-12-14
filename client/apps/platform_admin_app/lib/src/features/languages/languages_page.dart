import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_shell.dart';
import '../../ui/pt_tokens.dart';
import 'add_language_dialog.dart';
import 'language_failures.dart';

/// Language registry and readiness console at `/profile/languages`.
class LanguagesPage extends ConsumerWidget {
  const LanguagesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final registryAsync = ref.watch(platformLanguagesProvider);
    final coverageAsync = ref.watch(translationCoverageProvider);
    final languageStatuses = ref.watch(statusesProvider('language')).value;
    final wide = MediaQuery.sizeOf(context).width >= PtBreakpoints.tablet;

    final activeLanguages =
        (registryAsync.asData?.value ?? const <PlatformLanguage>[])
            .where((lang) => !lang.isRetired)
            .toList(growable: false)
          ..sort((a, b) {
            if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
            final order = a.sortOrder.compareTo(b.sortOrder);
            return order != 0 ? order : a.code.compareTo(b.code);
          });

    final defaultLanguages = activeLanguages
        .where((lang) => lang.isDefault)
        .toList(growable: false);
    final targetLanguages = activeLanguages
        .where((lang) => !lang.isDefault)
        .toList(growable: false);

    final liveCount = activeLanguages.where((l) => l.status == 'LIVE').length;
    final translatingCount = activeLanguages
        .where(
          (l) =>
              l.status == 'TRANSLATING' ||
              l.status == 'REVIEW' ||
              l.status == 'DRAFT',
        )
        .length;

    final subtitle = registryAsync.hasValue
        ? '${strings(activeLanguages.length == 1 ? PlatformAdminKeys.languagesCountOne : PlatformAdminKeys.languagesCountMany, {'count': activeLanguages.length})} · '
              '${strings(PlatformAdminKeys.languagesLiveCount, {'count': liveCount})} · '
              '${strings(PlatformAdminKeys.languagesTranslatingCount, {'count': translatingCount})}'
        : strings(PlatformAdminKeys.pageLanguagesCoverage);

    Future<void> addLanguage() async {
      final created = await showAddLanguageSheet(context);
      if (created == null || !context.mounted) return;
      ref.invalidate(platformLanguagesProvider);
      ref.invalidate(languageCatalogProvider);
      ref.invalidate(platformUiManifestProvider);
      ref.invalidate(translationCoverageProvider);
      ref.invalidate(readinessProvider(created.code));
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.accent,
          content: Text(strings(PlatformAdminKeys.languagesAddToastReady)),
        ),
      );
    }

    return PtShell(
      currentRoute: '/profile/languages',
      floatingAction: wide
          ? null
          : PtFloatingAction(
              key: const Key('btn-add-language'),
              label: strings(PlatformAdminKeys.languagesAddButton),
              icon: Icons.add_rounded,
              onPressed: addLanguage,
            ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gutterInsets = ptGutter(constraints.maxWidth);
          final gutter = gutterInsets.horizontal / 2;
          final bottomPad = wide ? 40.0 : 120.0;

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: PtLayout.maxContent),
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  gutter,
                  24,
                  gutter,
                  bottomPad,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _LanguagesHeader(
                      title: strings(
                        PlatformAdminKeys.sectionLanguagesCoverage,
                      ),
                      subtitle: subtitle,
                      wide: wide,
                      reviewLabel: strings(
                        PlatformAdminKeys.languagesOpenReviewDesk,
                      ),
                      addLabel: strings(PlatformAdminKeys.languagesAddButton),
                      onReview: () => context.go('/configuration/translations'),
                      onAdd: addLanguage,
                    ),
                    const SizedBox(height: 20),
                    if (registryAsync.isLoading && !registryAsync.hasValue)
                      _LanguagesLoadingSkeleton(wide: wide)
                    else if (registryAsync.hasError && !registryAsync.hasValue)
                      PtError(
                        message: strings(CommonKeys.statusUnhealthy),
                        retryLabel: strings(CommonKeys.buttonRetry),
                        onRetry: () =>
                            ref.invalidate(platformLanguagesProvider),
                      )
                    else ...[
                      _CoverageSummaryBand(
                        strings: strings,
                        wide: wide,
                        targetLanguages: targetLanguages,
                        translationCoverage: coverageAsync.asData?.value,
                      ),
                      if (defaultLanguages.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        for (var i = 0; i < defaultLanguages.length; i++) ...[
                          if (i > 0) const SizedBox(height: 12),
                          _SourceLanguageStrip(
                            key: i == 0
                                ? const Key('language-source-strip')
                                : ValueKey(
                                    'language-source-strip-${defaultLanguages[i].code}',
                                  ),
                            language: defaultLanguages[i],
                            languageStatuses: languageStatuses,
                          ),
                        ],
                      ],
                      const SizedBox(height: 20),
                      if (targetLanguages.isEmpty)
                        PtEmpty(
                          icon: Icons.translate_rounded,
                          title: strings(
                            PlatformAdminKeys.languagesEmptyTargetTitle,
                          ),
                          message: strings(
                            PlatformAdminKeys.languagesEmptyTargetBody,
                          ),
                          action: wide
                              ? PtButton(
                                  label: strings(
                                    PlatformAdminKeys.languagesAddButton,
                                  ),
                                  icon: Icons.add_rounded,
                                  variant: PtButtonVariant.tonal,
                                  onPressed: addLanguage,
                                )
                              : null,
                        )
                      else
                        _LanguageGrid(
                          builder: (twoUp, cardInnerWidth) => [
                            for (final lang in targetLanguages)
                              _LanguageCard(
                                key: ValueKey('language-card-${lang.code}'),
                                language: lang,
                                languageStatuses: languageStatuses,
                                pinFooter: twoUp,
                                cardInnerWidth: cardInnerWidth,
                                onInvalidated: () {
                                  ref.invalidate(platformLanguagesProvider);
                                  ref.invalidate(languageCatalogProvider);
                                  ref.invalidate(platformUiManifestProvider);
                                  ref.invalidate(translationCoverageProvider);
                                  ref.invalidate(readinessProvider(lang.code));
                                },
                              ),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LanguagesHeader extends StatelessWidget {
  const _LanguagesHeader({
    required this.title,
    required this.subtitle,
    required this.wide,
    required this.reviewLabel,
    required this.addLabel,
    required this.onReview,
    required this.onAdd,
  });

  final String title;
  final String subtitle;
  final bool wide;
  final String reviewLabel;
  final String addLabel;
  final VoidCallback onReview;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: type.page),
                const SizedBox(height: 4),
                Text(subtitle, style: type.meta),
              ],
            ),
          ),
          const SizedBox(width: 16),
          PtButton(
            key: const Key('btn-content-review'),
            label: reviewLabel,
            icon: Icons.rate_review_outlined,
            variant: PtButtonVariant.tonal,
            onPressed: onReview,
          ),
          const SizedBox(width: 10),
          PtButton(
            key: const Key('btn-add-language'),
            label: addLabel,
            icon: Icons.add_rounded,
            variant: PtButtonVariant.primary,
            onPressed: onAdd,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: type.page),
        const SizedBox(height: 4),
        Text(subtitle, style: type.meta),
        const SizedBox(height: 12),
        PtButton(
          key: const Key('btn-content-review'),
          label: reviewLabel,
          icon: Icons.rate_review_outlined,
          variant: PtButtonVariant.tonal,
          onPressed: onReview,
        ),
      ],
    );
  }
}

class _CoverageSummaryBand extends ConsumerWidget {
  const _CoverageSummaryBand({
    required this.strings,
    required this.wide,
    required this.targetLanguages,
    required this.translationCoverage,
  });

  final UiStrings strings;
  final bool wide;
  final List<PlatformLanguage> targetLanguages;
  final TranslationCoverage? translationCoverage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readinessList = <LanguageReadiness>[];
    var anyLoading = false;
    for (final lang in targetLanguages) {
      final async = ref.watch(readinessProvider(lang.code));
      if (async.isLoading && !async.hasValue) {
        anyLoading = true;
      } else if (async.hasValue) {
        readinessList.add(async.requireValue);
      }
    }

    final String overallValue;
    final String uiValue;
    final String contentValue;
    final String blockersValue;

    if (targetLanguages.isEmpty) {
      overallValue = '100%';
      uiValue = '—';
      contentValue = '—';
      blockersValue = '0';
    } else if (anyLoading && readinessList.isEmpty) {
      overallValue = '—';
      uiValue = '—';
      contentValue = '—';
      blockersValue = '—';
    } else if (readinessList.isEmpty) {
      overallValue = '—';
      uiValue = '—';
      contentValue = '—';
      blockersValue = '—';
    } else {
      final avgReadiness =
          (readinessList.fold<int>(0, (s, r) => s + r.readinessPercent) /
                  readinessList.length)
              .round();
      final uiApproved = readinessList.fold<int>(
        0,
        (s, r) => s + r.uiMessages.approved,
      );
      final uiTotal = readinessList.fold<int>(
        0,
        (s, r) => s + r.uiMessages.total,
      );
      final contentApproved = readinessList.fold<int>(
        0,
        (s, r) => s + r.contentApproved,
      );
      final contentTotal = readinessList.fold<int>(
        0,
        (s, r) => s + r.contentTotal,
      );
      final blockersCount = readinessList.fold<int>(
        0,
        (s, r) => s + r.blockers.length,
      );

      overallValue = '$avgReadiness%';
      uiValue = uiTotal > 0 ? '$uiApproved / $uiTotal' : '—';
      if (contentTotal > 0) {
        contentValue = '$contentApproved / $contentTotal';
      } else if (translationCoverage != null &&
          translationCoverage!.namespaces.isNotEmpty) {
        final nsTotal = translationCoverage!.namespaces.values.fold<int>(
          0,
          (s, n) => s + n.total,
        );
        final nsMissing = translationCoverage!.namespaces.values.fold<int>(
          0,
          (s, n) => s + n.missing.length,
        );
        final nsCovered = (nsTotal - nsMissing).clamp(0, nsTotal);
        contentValue = nsTotal > 0 ? '$nsCovered / $nsTotal' : '—';
      } else {
        contentValue = '—';
      }
      blockersValue = '$blockersCount';
    }

    final stats = [
      _SummaryStatTile(
        label: strings(PlatformAdminKeys.languagesOverallReadiness),
        value: overallValue,
      ),
      _SummaryStatTile(
        label: strings(PlatformAdminKeys.pageLanguagesCardInterfaceText),
        value: uiValue,
      ),
      _SummaryStatTile(
        label: strings(PlatformAdminKeys.pageLanguagesCardContent),
        value: contentValue,
      ),
      _SummaryStatTile(
        label: strings(PlatformAdminKeys.languagesBlockersLabel),
        value: blockersValue,
      ),
    ];

    return PtSurface(
      key: const Key('languages-coverage-summary'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
          final screenWidth = MediaQuery.sizeOf(context).width;
          if (screenWidth < 340 || constraints.maxWidth < 300) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < stats.length; i++) ...[
                  if (i > 0) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: PtPalette.border),
                    const SizedBox(height: 12),
                  ],
                  stats[i],
                ],
              ],
            );
          }
          if (!largeText && (wide || constraints.maxWidth >= 680)) {
            return Row(
              children: [
                for (var i = 0; i < stats.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      height: 44,
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      color: PtPalette.border,
                    ),
                  Expanded(child: stats[i]),
                ],
              ],
            );
          }
          final tileWidth = (constraints.maxWidth - 16) / 2;
          return Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final stat in stats) SizedBox(width: tileWidth, child: stat),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryStatTile extends StatelessWidget {
  const _SummaryStatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.meta),
        const SizedBox(height: 6),
        PtLiveCounter(
          label: label,
          value: value,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              style: type.section.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SourceLanguageStrip extends ConsumerWidget {
  const _SourceLanguageStrip({
    super.key,
    required this.language,
    required this.languageStatuses,
  });

  final PlatformLanguage language;
  final List<ReferenceRecord>? languageStatuses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final isRtl = language.direction.toLowerCase() == 'rtl';
    final statusPill = _buildLanguageStatusPill(
      strings,
      language.status,
      languageStatuses,
    );

    return PtSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // State-chip row scrolls horizontally: at 390px / 200% scale the
          // name, code and pills no longer fit one row, so instead of
          // wrapping to a second line the row stays single-line and a
          // clipped chip reads as "scroll for the rest". The 12px trailing
          // inset after the last chip keeps the end of the row off the
          // card edge when scrolled fully across.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  language.displayName,
                  style: type.section,
                  maxLines: 1,
                  softWrap: false,
                ),
                const SizedBox(width: 10),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    language.code,
                    style: type.meta.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
                const SizedBox(width: 10),
                PtPill(
                  label: strings(
                    isRtl
                        ? PlatformAdminKeys.labelDirectionRtl
                        : PlatformAdminKeys.labelDirectionLtr,
                  ),
                  tone: PtTone.neutral,
                  showDot: false,
                ),
                const SizedBox(width: 10),
                PtPill(
                  label: strings(PlatformAdminKeys.pageLanguagesSourceDefault),
                  tone: PtTone.info,
                  showDot: false,
                ),
                const SizedBox(width: 10),
                statusPill,
                const SizedBox(width: 12),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            strings(PlatformAdminKeys.languagesSourceLanguage),
            style: type.body.copyWith(color: PtPalette.muted),
          ),
        ],
      ),
    );
  }
}

class _LanguageGrid extends StatelessWidget {
  const _LanguageGrid({
    this.wide = false,
    this.children = const <Widget>[],
    this.builder,
  });

  final bool wide;
  final List<Widget> children;
  final List<Widget> Function(bool twoUp, double cardInnerWidth)? builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoUp = builder != null ? constraints.maxWidth >= 700 : wide;
        final cardPad = context.isPhone ? 32.0 : 40.0;
        final cardWidth = twoUp
            ? (constraints.maxWidth - 16) / 2
            : constraints.maxWidth;
        final cardInnerWidth = cardWidth - cardPad;
        final items = builder != null
            ? builder!(twoUp, cardInnerWidth)
            : children;
        if (!twoUp) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: 16),
                items[i],
              ],
            ],
          );
        }
        final rows = <List<Widget>>[];
        for (var i = 0; i < items.length; i += 2) {
          rows.add(
            items.sublist(i, i + 2 > items.length ? items.length : i + 2),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: rows[r][0]),
                    const SizedBox(width: 16),
                    Expanded(
                      child: rows[r].length > 1
                          ? rows[r][1]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _LanguageCard extends ConsumerWidget {
  const _LanguageCard({
    super.key,
    required this.language,
    required this.languageStatuses,
    required this.onInvalidated,
    this.pinFooter = false,
    this.cardInnerWidth = 0,
  });

  final PlatformLanguage language;
  final List<ReferenceRecord>? languageStatuses;
  final VoidCallback onInvalidated;
  final bool pinFooter;
  final double cardInnerWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final readinessAsync = language.isDefault
        ? null
        : ref.watch(readinessProvider(language.code));
    final readiness = readinessAsync?.asData?.value;
    final isRtl = language.direction.toLowerCase() == 'rtl';

    final statusPill = _buildLanguageStatusPill(
      strings,
      language.status,
      languageStatuses,
    );

    return Container(
      decoration: BoxDecoration(
        color: PtPalette.card,
        border: Border.all(color: PtPalette.border),
        borderRadius: BorderRadius.circular(PtShape.card),
        boxShadow: PtPalette.lift1,
      ),
      padding: EdgeInsetsDirectional.all(context.isPhone ? 16 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: pinFooter ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      language.displayName,
                      style: type.section,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            language.code,
                            style: type.meta.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        PtPill(
                          label: strings(
                            isRtl
                                ? PlatformAdminKeys.labelDirectionRtl
                                : PlatformAdminKeys.labelDirectionLtr,
                          ),
                          tone: PtTone.neutral,
                          showDot: false,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              statusPill,
              if (!language.isDefault)
                PtMenuButton<String>(
                  key: ValueKey('language-menu-${language.code}'),
                  tooltip: strings(PlatformAdminKeys.languagesRetireTitle),
                  onSelected: (value) {
                    if (value == 'retire') {
                      _retire(context, ref, strings);
                    }
                  },
                  items: [
                    PtMenuItem<String>(
                      itemKey: ValueKey('retire-${language.code}'),
                      value: 'retire',
                      label: strings(PlatformAdminKeys.languagesRetireTitle),
                      danger: true,
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (language.isDefault) ...[
            Text(
              strings(PlatformAdminKeys.languagesSourceLanguage),
              style: type.body.copyWith(color: PtPalette.muted),
            ),
          ] else if (readinessAsync != null &&
              readinessAsync.isLoading &&
              readiness == null) ...[
            const PtSkeleton(height: 36, width: 120),
            const SizedBox(height: 10),
            const PtSkeleton(height: 8),
            const SizedBox(height: 14),
            const PtSkeleton(height: 18),
            const SizedBox(height: 8),
            const PtSkeleton(height: 18),
          ] else if (readiness != null) ...[
            _ReadinessMeterBlock(
              readiness: readiness,
              label: language.nativeName,
            ),
            const SizedBox(height: 14),
            _CoverageMetricRow(
              label: strings(PlatformAdminKeys.pageLanguagesCardInterfaceText),
              approved: readiness.uiMessages.approved,
              total: readiness.uiMessages.total,
            ),
            const SizedBox(height: 8),
            _CoverageMetricRow(
              label: strings(PlatformAdminKeys.pageLanguagesCardContent),
              approved: readiness.contentApproved,
              total: readiness.contentTotal,
            ),
            if (readiness.blockers.isNotEmpty) ...[
              const SizedBox(height: 14),
              _BlockersPreview(strings: strings, blockers: readiness.blockers),
            ],
          ] else ...[
            Text(
              strings(PlatformAdminKeys.languagesCardNoContent),
              style: type.meta,
            ),
          ],
          if (!language.isDefault) ...[
            if (pinFooter) const Spacer() else const SizedBox(height: 16),
            const Divider(height: 1, color: PtPalette.border),
            const SizedBox(height: 14),
            _LanguageCardFooter(
              languageCode: language.code,
              cardInnerWidth: cardInnerWidth,
              reviewLabel: strings(PlatformAdminKeys.languagesReviewAction),
              appsLabel: strings(PlatformAdminKeys.pageLanguagesAppsOpen),
              coverageLabel: strings(
                PlatformAdminKeys.languagesCoverageDetails,
              ),
              hasContentDetails:
                  readiness != null && readiness.content.isNotEmpty,
              onReview: () {
                final uiMissing = readiness?.uiMessages.missing ?? 0;
                context.go(
                  uiMissing > 0
                      ? '/configuration/translations?lang=${language.code}&scope=ui'
                      : '/configuration/translations?lang=${language.code}',
                );
              },
              onApps: () => _showAppCoverage(context, ref, strings),
              onCoverageDetails:
                  readiness != null && readiness.content.isNotEmpty
                  ? () => _showContentDetails(context, strings, readiness)
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showContentDetails(
    BuildContext context,
    UiStrings strings,
    LanguageReadiness readiness,
  ) async {
    final entries = readiness.content.entries.toList(growable: false);
    await showPtModal<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
          ),
          child: PtSheet(
            title:
                '${language.displayName} · ${strings(PlatformAdminKeys.pageLanguagesCardContent)}',
            trailing: IconButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              icon: const Icon(Icons.close_rounded, color: PtPalette.muted),
              tooltip: strings(CommonKeys.buttonClose),
            ),
            child: Flexible(
              child: PtSurface(
                padding: EdgeInsets.zero,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: entries.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: PtPalette.border),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return PtRowTile(
                      title: Text(entry.key, style: context.ptType.cardTitle),
                      trailing: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '${entry.value.approved} / ${entry.value.total}',
                          style: context.ptType.number,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAppCoverage(
    BuildContext context,
    WidgetRef ref,
    UiStrings strings,
  ) async {
    await showPtModal<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 540,
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
          ),
          child: PtSheet(
            title:
                '${language.displayName} · ${strings(PlatformAdminKeys.pageLanguagesAppsTitle)}',
            trailing: IconButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              icon: const Icon(Icons.close_rounded, color: PtPalette.muted),
              tooltip: strings(CommonKeys.buttonClose),
            ),
            child: Flexible(
              child: Consumer(
                builder: (context, ref, _) {
                  final coverage = ref.watch(
                    appCoverageProvider(language.code),
                  );
                  return coverage.when(
                    loading: () => const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PtSkeleton(height: 52),
                        SizedBox(height: 8),
                        PtSkeleton(height: 52),
                        SizedBox(height: 8),
                        PtSkeleton(height: 52),
                      ],
                    ),
                    error: (_, _) => PtError(
                      message: strings(CommonKeys.stateError),
                      retryLabel: strings(CommonKeys.buttonRetry),
                      onRetry: () =>
                          ref.invalidate(appCoverageProvider(language.code)),
                    ),
                    data: (rows) {
                      if (rows.isEmpty) {
                        return PtEmpty(
                          icon: Icons.apps_rounded,
                          title: strings(CommonKeys.emptyTitle),
                          message: strings(
                            PlatformAdminKeys.languagesCardNoContent,
                          ),
                        );
                      }
                      return PtSurface(
                        padding: EdgeInsets.zero,
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: rows.length,
                          separatorBuilder: (_, _) =>
                              const Divider(height: 1, color: PtPalette.border),
                          itemBuilder: (context, index) => _AppCoverageRow(
                            strings: strings,
                            row: rows[index],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _retire(
    BuildContext context,
    WidgetRef ref,
    UiStrings strings,
  ) async {
    final confirmed = await showPtModal<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: PtSheet(
            title: strings(PlatformAdminKeys.languagesRetireTitle),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings(PlatformAdminKeys.languagesRetireBody),
                  style: sheetContext.ptType.body,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    PtButton(
                      label: strings(CommonKeys.buttonCancel),
                      variant: PtButtonVariant.ghost,
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                    ),
                    const SizedBox(width: 8),
                    PtButton(
                      key: Key('retire-confirm-${language.code}'),
                      label: strings(PlatformAdminKeys.languagesRetireConfirm),
                      variant: PtButtonVariant.danger,
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(platformConfigActionsProvider)
          .retireLanguage(language.code);
      if (!context.mounted) return;
      onInvalidated();
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: PtPalette.accent,
            content: Text(strings(PlatformAdminKeys.languagesRetireToast)),
          ),
        );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: PtPalette.danger,
            content: Text(languageRetireErrorText(strings, error)),
          ),
        );
    }
  }
}

class _ReadinessMeterBlock extends StatelessWidget {
  const _ReadinessMeterBlock({required this.readiness, required this.label});

  final LanguageReadiness readiness;
  final String label;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final pct = readiness.readinessPercent.clamp(0, 100);
    final fillColor = pct >= 100 ? PtPalette.accent : PtPalette.warning;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PtLiveCounter(
              label: label,
              value: '$pct%',
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '$pct%',
                  style: type.hero.copyWith(
                    color: pct >= 100 ? PtPalette.accent : PtPalette.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(PtShape.pill),
              child: SizedBox(
                height: 8,
                child: LinearProgressIndicator(
                  value: pct / 100.0,
                  backgroundColor: PtPalette.track,
                  valueColor: AlwaysStoppedAnimation<Color>(fillColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverageMetricRow extends StatelessWidget {
  const _CoverageMetricRow({
    required this.label,
    required this.approved,
    required this.total,
  });

  final String label;
  final int approved;
  final int total;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final counts = total > 0 ? '$approved / $total' : '$approved';
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.3;

    final counter = PtLiveCounter(
      label: label,
      value: counts,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(counts, style: type.number),
      ),
    );

    if (largeText) {
      return SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(label, style: type.meta),
            counter,
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(child: Text(label, style: type.meta)),
        const SizedBox(width: 12),
        counter,
      ],
    );
  }
}

Widget _buildLanguageStatusPill(
  UiStrings strings,
  String code,
  List<ReferenceRecord>? languageStatuses,
) {
  ReferenceRecord? matched;
  if (languageStatuses != null) {
    final target = normalizeStatusCode(code);
    for (final record in languageStatuses) {
      if (normalizeStatusCode(record.code) == target) {
        matched = record;
        break;
      }
    }
  }

  final resolvedLabel = matched != null && matched.labelKey.isNotEmpty
      ? (strings.resolveFlatKey(matched.labelKey) ??
            strings(_languageStatusFallbackKey(code)))
      : strings(_languageStatusFallbackKey(code));

  final PtTone tone;
  if (matched != null && matched.tone.isNotEmpty) {
    tone = ptToneFromString(matched.tone);
  } else {
    tone = switch (code.toUpperCase()) {
      'LIVE' => PtTone.success,
      'RETIRED' => PtTone.neutral,
      _ => PtTone.warning,
    };
  }
  return PtPill(label: resolvedLabel, tone: tone);
}

UiMessageKey _languageStatusFallbackKey(String status) {
  switch (status.toUpperCase()) {
    case 'LIVE':
      return PlatformAdminKeys.statusLanguageLive;
    case 'DRAFT':
      return PlatformAdminKeys.statusLanguageDraft;
    case 'TRANSLATING':
      return PlatformAdminKeys.statusLanguageTranslating;
    case 'REVIEW':
      return PlatformAdminKeys.statusLanguageReview;
    case 'RETIRED':
      return PlatformAdminKeys.statusLanguageRetired;
    default:
      return PlatformAdminKeys.statusLanguageDraft;
  }
}

class _BlockersPreview extends StatelessWidget {
  const _BlockersPreview({required this.strings, required this.blockers});

  final UiStrings strings;
  final List<ReadinessBlocker> blockers;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final visible = blockers.take(2).toList(growable: false);
    final overflow = blockers.length - visible.length;

    return PtSurface(
      tone: PtSurfaceTone.sunken,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: PtPalette.warning,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox(width: 6, height: 6),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    visible[i].message.isNotEmpty
                        ? visible[i].message
                        : visible[i].code,
                    style: type.meta.copyWith(color: PtPalette.ink),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          if (overflow > 0) ...[
            const SizedBox(height: 6),
            Text(
              strings(PlatformAdminKeys.languagesMoreBlockers, {
                'count': overflow,
              }),
              style: type.micro.copyWith(
                color: PtPalette.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const Map<String, UiMessageKey> _appLabelKeys = <String, UiMessageKey>{
  'common': PlatformAdminKeys.pageLanguagesAppCommon,
  'platform_admin': PlatformAdminKeys.pageLanguagesAppPlatformAdmin,
  'workshop_admin': PlatformAdminKeys.pageLanguagesAppWorkshopAdmin,
  'technician': PlatformAdminKeys.pageLanguagesAppTechnician,
};

class _AppCoverageRow extends StatelessWidget {
  const _AppCoverageRow({required this.strings, required this.row});

  final UiStrings strings;
  final AppCoverageRow row;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final labelKey = _appLabelKeys[row.app];
    final label = labelKey == null ? row.app : strings(labelKey);
    final ratio = row.total > 0
        ? (row.translated / row.total).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: type.cardTitle)),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  strings(PlatformAdminKeys.pageLanguagesAppsCount, {
                    'translated': row.translated,
                    'total': row.total,
                  }),
                  style: type.number.copyWith(
                    color: row.missing > 0
                        ? PtPalette.warning
                        : PtPalette.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(PtShape.pill),
            child: SizedBox(
              height: 6,
              child: LinearProgressIndicator(
                value: ratio,
                backgroundColor: PtPalette.track,
                valueColor: AlwaysStoppedAnimation<Color>(
                  row.missing > 0 ? PtPalette.warning : PtPalette.accent,
                ),
              ),
            ),
          ),
          if (!row.catalog) ...[
            const SizedBox(height: 6),
            Text(
              strings(PlatformAdminKeys.pageLanguagesAppsNoCatalog),
              style: type.micro,
            ),
          ],
        ],
      ),
    );
  }
}

class _LanguagesLoadingSkeleton extends StatelessWidget {
  const _LanguagesLoadingSkeleton({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PtSurface(child: PtSkeleton(height: 52)),
        const SizedBox(height: 20),
        _LanguageGrid(
          wide: wide,
          children: const [
            PtSurface(child: PtSkeleton(height: 200)),
            PtSurface(child: PtSkeleton(height: 200)),
          ],
        ),
      ],
    );
  }
}

class _LanguageCardFooter extends StatelessWidget {
  const _LanguageCardFooter({
    required this.languageCode,
    required this.cardInnerWidth,
    required this.reviewLabel,
    required this.appsLabel,
    required this.coverageLabel,
    required this.hasContentDetails,
    required this.onReview,
    required this.onApps,
    this.onCoverageDetails,
  });

  final String languageCode;
  final double cardInnerWidth;
  final String reviewLabel;
  final String appsLabel;
  final String coverageLabel;
  final bool hasContentDetails;
  final VoidCallback onReview;
  final VoidCallback onApps;
  final VoidCallback? onCoverageDetails;

  double _measureButtonWidth(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: context.ptType.body.copyWith(fontWeight: FontWeight.w600),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    // 18 icon + 8 gap + text + 36 horizontal padding + 4 border/safety.
    return painter.width + 66.0;
  }

  @override
  Widget build(BuildContext context) {
    final rowWidth =
        _measureButtonWidth(context, reviewLabel) +
        8.0 +
        _measureButtonWidth(context, appsLabel) +
        (hasContentDetails
            ? 8.0 + _measureButtonWidth(context, coverageLabel)
            : 0.0);

    if (rowWidth <= cardInnerWidth) {
      return Row(
        children: [
          PtButton(
            key: ValueKey('review-$languageCode'),
            label: reviewLabel,
            icon: Icons.rate_review_outlined,
            variant: PtButtonVariant.tonal,
            onPressed: onReview,
          ),
          const SizedBox(width: 8),
          PtButton(
            key: ValueKey('language-apps-$languageCode'),
            label: appsLabel,
            icon: Icons.apps_rounded,
            variant: PtButtonVariant.ghost,
            onPressed: onApps,
          ),
          if (hasContentDetails) ...[
            const SizedBox(width: 8),
            PtButton(
              key: ValueKey('language-coverage-$languageCode'),
              label: coverageLabel,
              icon: Icons.analytics_outlined,
              variant: PtButtonVariant.ghost,
              onPressed: onCoverageDetails,
            ),
          ],
        ],
      );
    }

    // The two-ghost row underneath must be measured too: at narrow card
    // widths (e.g. 1024 px viewports, two-up cards) each ghost would only
    // get half the card, which truncates "App coverage" / "Coverage
    // details". Only keep the side-by-side ghosts when both measured
    // widths (icon + gap + padding, at the active text scale) fit, and
    // share the row in proportion to those measured widths — equal halves
    // starve the longer label even when the pair fits in sum.
    final appsWidth = _measureButtonWidth(context, appsLabel);
    final coverageWidth = hasContentDetails
        ? _measureButtonWidth(context, coverageLabel)
        : 0.0;
    final ghostRowWidth =
        appsWidth + (hasContentDetails ? 8.0 + coverageWidth : 0.0);

    if (ghostRowWidth <= cardInnerWidth) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtButton(
            key: ValueKey('review-$languageCode'),
            label: reviewLabel,
            icon: Icons.rate_review_outlined,
            variant: PtButtonVariant.tonal,
            onPressed: onReview,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                flex: appsWidth.round().clamp(1, 100000),
                child: PtButton(
                  key: ValueKey('language-apps-$languageCode'),
                  label: appsLabel,
                  icon: Icons.apps_rounded,
                  variant: PtButtonVariant.ghost,
                  onPressed: onApps,
                ),
              ),
              if (hasContentDetails) ...[
                const SizedBox(width: 8),
                Flexible(
                  flex: coverageWidth.round().clamp(1, 100000),
                  child: PtButton(
                    key: ValueKey('language-coverage-$languageCode'),
                    label: coverageLabel,
                    icon: Icons.analytics_outlined,
                    variant: PtButtonVariant.ghost,
                    onPressed: onCoverageDetails,
                  ),
                ),
              ],
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtButton(
          key: ValueKey('review-$languageCode'),
          label: reviewLabel,
          icon: Icons.rate_review_outlined,
          variant: PtButtonVariant.tonal,
          onPressed: onReview,
        ),
        const SizedBox(height: 8),
        PtButton(
          key: ValueKey('language-apps-$languageCode'),
          label: appsLabel,
          icon: Icons.apps_rounded,
          variant: PtButtonVariant.ghost,
          onPressed: onApps,
        ),
        if (hasContentDetails) ...[
          const SizedBox(height: 8),
          PtButton(
            key: ValueKey('language-coverage-$languageCode'),
            label: coverageLabel,
            icon: Icons.analytics_outlined,
            variant: PtButtonVariant.ghost,
            onPressed: onCoverageDetails,
          ),
        ],
      ],
    );
  }
}
